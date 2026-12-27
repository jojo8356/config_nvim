-- C / C++ : clangd (LSP), codelldb (debug), clang-format, clang-tidy,
-- build CMake/Make, tests CTest.
--
-- Le LSP est configuré dans lua/configs/lspconfig.lua ; le formatage dans
-- lua/configs/conform.lua ; le lint dans lua/configs/lint.lua.
-- Ce fichier gère le debug et les commandes de build.

local opts = { buffer = true, silent = true }

local function map(mode, lhs, rhs, desc)
  vim.keymap.set(mode, lhs, rhs, vim.tbl_extend("force", opts, { desc = desc }))
end

local function is_dir(path)
  return path ~= nil and path ~= "" and vim.fn.isdirectory(path) == 1
end

local function is_file(path)
  return path ~= nil and path ~= "" and vim.fn.filereadable(path) == 1
end

-- ---------------------------------------------------------------------------
-- Projet
-- ---------------------------------------------------------------------------

-- Racine du projet C : on privilégie les marqueurs « build » avant `.git`,
-- sinon on tombe sur le dépôt entier et clangd perd son contexte.
local function root()
  return vim.fs.root(0, {
    "compile_commands.json",
    "compile_flags.txt",
    ".clangd",
    ".clang-tidy",
    "CMakeLists.txt",
    "Makefile",
    "meson.build",
    ".git",
  }) or vim.fn.getcwd()
end

-- Répertoire de build (celui où CMake génère compile_commands.json).
local function build_dir()
  local r = root()
  for _, candidate in ipairs { r .. "/build", r } do
    if is_dir(candidate) then
      return candidate
    end
  end
  return r
end

-- Répertoire contenant compile_commands.json (nécessaire à clang-tidy et
-- utile à clangd via `.clangd` -> CompilationDatabase).
local function compile_commands_dir()
  local r = root()
  for _, candidate in ipairs { r, r .. "/build" } do
    if is_file(candidate .. "/compile_commands.json") then
      return candidate
    end
  end
  return nil
end

local function has_cmake()
  return is_file(root() .. "/CMakeLists.txt")
end

local function has_makefile()
  return is_file(root() .. "/Makefile") or is_file(root() .. "/makefile")
end

-- ---------------------------------------------------------------------------
-- Terminaux
-- ---------------------------------------------------------------------------

local function term(cmd, cwd)
  vim.cmd "tabnew"
  vim.cmd("lcd " .. vim.fn.fnameescape(cwd or root()))
  vim.fn.termopen(cmd, { cwd = cwd or root() })
  vim.cmd "startinsert"
end

-- ---------------------------------------------------------------------------
-- Build
-- ---------------------------------------------------------------------------

-- Configure CMake en exportant la base de compilation (indispensable pour
-- que clangd et clang-tidy connaissent les flags du projet).
local function configure()
  if not has_cmake() then
    vim.notify("C: pas de CMakeLists.txt dans ce projet", vim.log.levels.WARN)
    return
  end

  local dir = root() .. "/build"
  term("cmake -S " .. vim.fn.shellescape(root()) .. " -B " .. vim.fn.shellescape(dir) .. " -DCMAKE_EXPORT_COMPILE_COMMANDS=1 -DCMAKE_BUILD_TYPE=Debug", root())
end

local function build()
  if has_cmake() then
    term("cmake --build " .. vim.fn.shellescape(build_dir()), root())
  elseif has_makefile() then
    term("make", root())
  else
    vim.notify("C: ni CMakeLists.txt ni Makefile dans ce projet", vim.log.levels.WARN)
  end
end

local function clean()
  if has_cmake() then
    term("cmake --build " .. vim.fn.shellescape(build_dir()) .. " --target clean", root())
  elseif has_makefile() then
    term("make clean", root())
  else
    vim.notify "C: aucun système de build détecté"
  end
end

-- Tests : CTest si projet CMake, sinon la cible `test` du Makefile.
local function test()
  if has_cmake() then
    term("ctest --test-dir " .. vim.fn.shellescape(build_dir()) .. " --output-on-failure", root())
  elseif has_makefile() then
    term("make test", root())
  else
    vim.notify "C: aucun système de build détecté"
  end
end

-- ---------------------------------------------------------------------------
-- Compilation d'un fichier isolé
-- ---------------------------------------------------------------------------

-- Compile le fichier courant avec les symboles de debug et renvoie le
-- chemin du binaire produit (ou nil en cas d'échec).
local function compile_current()
  local src = vim.fn.expand "%:p"
  if src == "" then
    return nil
  end

  local is_cpp = vim.bo.filetype == "cpp" or vim.bo.filetype == "objcpp"
  local cc = is_cpp and "g++" or "gcc"
  if vim.fn.executable(cc) ~= 1 then
    cc = is_cpp and "clang++" or "clang"
  end

  local out = vim.fn.tempname()
  vim.fn.system { cc, "-g", "-O0", "-o", out, src }

  if vim.v.shell_error ~= 0 then
    vim.notify("C: échec de la compilation de " .. vim.fn.fnamemodify(src, ":t"), vim.log.levels.ERROR)
    return nil
  end

  return out
end

-- Lance le fichier courant (compilation puis exécution).
local function run()
  local src = vim.fn.expand "%:p"
  if src == "" then
    return
  end

  local out = compile_current()
  if not out then
    return
  end

  term(out .. " " .. vim.fn.shellescape(vim.fn.input "Args: "), vim.fn.fnamemodify(src, ":p:h"))
end

-- Lance le binaire déjà construit (build/<nom>), s'il existe.
local function run_built()
  local name = vim.fn.fnamemodify(vim.fn.expand "%:p:r", ":t")
  local candidates = {
    build_dir() .. "/" .. name,
    root() .. "/" .. name,
  }

  for _, candidate in ipairs(candidates) do
    if is_file(candidate) then
      term(candidate, root())
      return
    end
  end

  vim.notify("C: binaire " .. name .. " introuvable (lance d'abord <leader>cb)", vim.log.levels.WARN)
end

-- ---------------------------------------------------------------------------
-- Lint : clang-tidy
-- ---------------------------------------------------------------------------

local function lint_current()
  local src = vim.fn.expand "%:p"
  if src == "" then
    return
  end

  local tidy = vim.fn.stdpath "data" .. "/mason/bin/clang-tidy"
  if vim.fn.executable(tidy) ~= 1 then
    vim.notify("C: clang-tidy n'est pas installé (Mason : clang-tidy)", vim.log.levels.WARN)
    return
  end

  local cmd = { tidy }
  local cc_dir = compile_commands_dir()
  if cc_dir then
    vim.list_extend(cmd, { "-p", cc_dir })
  end
  vim.list_extend(cmd, { src })

  term(table.concat(vim.tbl_map(vim.fn.shellescape, cmd), " "), root())
end

-- ---------------------------------------------------------------------------
-- Debug (codelldb)
-- ---------------------------------------------------------------------------

local dap_ok, dap = pcall(require, "dap")

if dap_ok then
  -- codelldb >= 1.11 supporte stdio : le type "executable" est plus simple
  -- et plus robuste que le serveur TCP.
  local codelldb = vim.fn.stdpath "data" .. "/mason/bin/codelldb"
  if vim.fn.executable(codelldb) ~= 1 then
    local on_path = vim.fn.exepath "codelldb"
    codelldb = on_path ~= "" and on_path or nil
  end

  if codelldb then
    dap.adapters.codelldb = {
      type = "executable",
      command = codelldb,
    }
  end

  dap.configurations.c = {
    {
      name = "Compile & debug current file",
      type = "codelldb",
      request = "launch",
      program = compile_current,
      cwd = "${fileDirname}",
      stopOnEntry = false,
      args = function()
        return vim.split(vim.fn.input "Args: ", " ", { trimempty = true })
      end,
    },
    {
      name = "Debug built executable",
      type = "codelldb",
      request = "launch",
      program = function()
        local name = vim.fn.fnamemodify(vim.fn.expand "%:p:r", ":t")
        local candidate = build_dir() .. "/" .. name
        if is_file(candidate) then
          return candidate
        end
        return vim.fn.input("Path to executable: ", build_dir() .. "/", "file")
      end,
      cwd = "${fileDirname}",
      stopOnEntry = false,
    },
    {
      name = "Attach to process",
      type = "codelldb",
      request = "attach",
      pid = function()
        return tonumber(vim.fn.input "PID: ")
      end,
    },
  }

  dap.configurations.cpp = dap.configurations.c
end

-- ---------------------------------------------------------------------------
-- Commandes
-- ---------------------------------------------------------------------------

vim.api.nvim_create_user_command("CConfigure", configure, { desc = "C: configure CMake (compile_commands.json)" })
vim.api.nvim_create_user_command("CBuild", build, { desc = "C: build the project" })
vim.api.nvim_create_user_command("CClean", clean, { desc = "C: clean the build" })
vim.api.nvim_create_user_command("CTest", test, { desc = "C: run the tests" })
vim.api.nvim_create_user_command("CRun", run, { desc = "C: compile and run the current file" })
vim.api.nvim_create_user_command("CRunBuilt", run_built, { desc = "C: run the built executable" })
vim.api.nvim_create_user_command("CLint", lint_current, { desc = "C: run clang-tidy on the current file" })

-- ---------------------------------------------------------------------------
-- Raccourcis
-- ---------------------------------------------------------------------------

map("n", "<leader>cr", run, "C: compile and run")
map("n", "<leader>cb", build, "C: build")
map("n", "<leader>ct", test, "C: test")
map("n", "<leader>cx", clean, "C: clean")
map("n", "<leader>cl", lint_current, "C: clang-tidy")
map("n", "<leader>ck", configure, "C: configure CMake")

if dap_ok then
  map("n", "<leader>cd", dap.continue, "C: debug")
  map("n", "<leader>cp", dap.toggle_breakpoint, "C: toggle breakpoint")
end

-- ---------------------------------------------------------------------------
-- Options locales
-- ---------------------------------------------------------------------------

vim.opt_local.tabstop = 4
vim.opt_local.shiftwidth = 4
vim.opt_local.softtabstop = 4
vim.opt_local.expandtab = true
