local lint = require "lint"

local mason_bin = vim.fn.stdpath "data" .. "/mason/bin"

lint.linters_by_ft = {
  php = { "php" }, -- php -l uniquement
  python = { "mypy" },
  c = { "clangtidy" },
  cpp = { "clangtidy" },
}

if lint.linters.php then
  lint.linters.php.cmd = "php"
  lint.linters.php.args = { "-l" }
end

-- clang-tidy : installé par Mason. Il lit `.clang-tidy` et, avec l'option
-- `-p <dir>`, la base de compilation (compile_commands.json) pour connaître
-- les flags du projet.
if lint.linters.clangtidy then
  lint.linters.clangtidy.cmd = mason_bin .. "/clang-tidy"
  lint.linters.clangtidy.args = { "--quiet" }
  lint.linters.clangtidy.stream = "both"
end

local function executable_linter_names(names)
  local available = {}
  for _, name in ipairs(names) do
    local linter = lint.linters[name]
    local cmd = linter and linter.cmd
    if type(cmd) == "function" then
      cmd = cmd()
    end
    if type(cmd) == "string" and vim.fn.executable(cmd) == 1 then
      table.insert(available, name)
    end
  end
  return available
end

lint.linters_by_ft.php = executable_linter_names(lint.linters_by_ft.php)
lint.linters_by_ft.python = executable_linter_names(lint.linters_by_ft.python)
lint.linters_by_ft.c = executable_linter_names(lint.linters_by_ft.c)
lint.linters_by_ft.cpp = executable_linter_names(lint.linters_by_ft.cpp)

-- ---------------------------------------------------------------------------
-- Arguments dépendants du projet
-- ---------------------------------------------------------------------------

-- Répertoire contenant compile_commands.json (nécessaire à clang-tidy).
local function compile_commands_dir()
  local root = vim.fs.root(0, {
    "compile_commands.json",
    "compile_flags.txt",
    ".clangd",
    "CMakeLists.txt",
    "Makefile",
    ".git",
  })

  if not root then
    return nil
  end

  for _, candidate in ipairs { root, root .. "/build" } do
    if vim.fn.filereadable(candidate .. "/compile_commands.json") == 1 then
      return candidate
    end
  end

  return nil
end

-- nvim-lint n'a pas de champ `extra_args` (c'est un concept null-ls) :
-- les arguments se modifient via `wrap_linter`, qui est appelé avant
-- l'évaluation de `cmd`/`args`.
local function wrap_linter(linter)
  if linter.name == "clangtidy" then
    local dir = compile_commands_dir()
    if dir then
      linter.args = vim.list_extend({ "-p", dir }, linter.args or {})
    end
  elseif linter.name == "mypy" then
    -- mypy doit utiliser l'interpréteur du venv actif (venv-selector définit
    -- VIRTUAL_ENV / CONDA_PREFIX).
    local venv = os.getenv "VIRTUAL_ENV" or os.getenv "CONDA_PREFIX"
    if venv then
      local python = venv .. "/bin/python"
      if vim.fn.executable(python) == 1 then
        linter.args = vim.list_extend({ "--python-executable", python }, linter.args or {})
      end
    end
  end

  return linter
end

-- ---------------------------------------------------------------------------

-- Un seul groupe, un seul déclenchement : le lint tourne à l'enregistrement
-- (et uniquement là). Un lint sur chaque BufEnter / InsertLeave relançait
-- les linters en continu et contribuait au ralentissement.
local lint_group = vim.api.nvim_create_augroup("user_lint", { clear = true })

vim.api.nvim_create_autocmd("BufWritePost", {
  group = lint_group,
  pattern = { "*.php", "*.py", "*.c", "*.cpp", "*.cc", "*.cxx", "*.h", "*.hpp" },
  callback = function()
    lint.try_lint(nil, { wrap_linter = wrap_linter })
  end,
})
