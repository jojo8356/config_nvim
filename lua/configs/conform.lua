local PHP_TAB_WIDTH = 4

-- Préférer les dépendances du projet PHP, puis le plugin installé globalement
-- avec npm. Un chemin absolu évite la résolution depuis le dossier Neovim.
local function prettier_php_plugin(ctx)
  local dir = ctx.dirname
  while dir and dir ~= "" do
    local candidate = dir .. "/node_modules/@prettier/plugin-php/src/index.mjs"
    if vim.fn.filereadable(candidate) == 1 then
      return candidate
    end

    local parent = vim.fs.dirname(dir)
    if not parent or parent == dir then
      break
    end
    dir = parent
  end

  -- Installation globale si nécessaire :
  -- npm install --global prettier @prettier/plugin-php
  if vim.fn.executable "npm" == 1 then
    local output = vim.fn.system { "npm", "root", "-g" }
    local shell_error = vim.v.shell_error
    local npm_root = vim.fn.trim(output)
    if shell_error == 0 and npm_root ~= "" then
      local candidate = npm_root .. "/@prettier/plugin-php/src/index.mjs"
      if vim.fn.filereadable(candidate) == 1 then
        return candidate
      end
    end
  end

  -- Permet aussi à Prettier de résoudre le plugin depuis le cwd du projet.
  return "@prettier/plugin-php"
end

-- useTabs=true et tabWidth=4 priment sur les configurations du projet.
local function prettier_php_args(ctx)
  return {
    "--stdin-filepath",
    "$FILENAME",
    "--parser",
    "php",
    "--plugin",
    prettier_php_plugin(ctx),
    "--use-tabs",
    "--tab-width",
    tostring(PHP_TAB_WIDTH),
  }
end

local options = {
  formatters_by_ft = {
    javascript = { "prettier" },
    typescript = { "prettier" },
    javascriptreact = { "prettier" },
    typescriptreact = { "prettier" },
    -- Forcer Prettier pour HTML/CSS au save, sans passer par le formatage LSP.
    html = { "prettier", lsp_format = "never" },
    css = { "prettier", lsp_format = "never" },
    json = { "prettier" },
    markdown = { "prettier" },
    python = { "ruff_fix", "ruff_organize_imports", "ruff_format" },
    java = { "google-java-format" },
    c = { "clang-format" },
    cpp = { "clang-format" },
    objc = { "clang-format" },
    objcpp = { "clang-format" },
    sql = { "sql_formatter" },
    pgsql = { "sql_formatter" },
    plpgsql = { "sql_formatter" },
    -- Ne pas retomber sur un formateur LSP qui pourrait remettre des espaces.
    php = { "prettier_php", lsp_format = "never" },
  },
  formatters = {
    prettier_php = {
      inherit = "prettier",
      stdin = true,
      args = function(_, ctx)
        return prettier_php_args(ctx)
      end,
      range_args = function(_, ctx)
        local args = prettier_php_args(ctx)
        local start_offset, end_offset =
          require("conform.util").get_offsets_from_range(ctx.buf, ctx.range)
        return vim.list_extend(args, {
          "--range-start=" .. start_offset,
          "--range-end=" .. end_offset,
        })
      end,
    },
  },
  -- Les réglages par filetype sont prioritaires. Les autres langages
  -- conservent le formatage LSP en fallback.
  default_format_opts = {
    lsp_format = "fallback",
  },

  format_on_save = {
    timeout_ms = 3000,
  },
}

return options
