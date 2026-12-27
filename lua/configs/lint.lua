local lint = require "lint"

lint.linters_by_ft = {
  php = { "php" }, -- php -l uniquement
}

local group = vim.api.nvim_create_augroup("php_lint", { clear = true })

vim.api.nvim_create_autocmd("BufWritePost", {
  group = group,
  pattern = "*.php",
  callback = function()
    lint.try_lint()
  end,
})

local function executable_linter_names(names)
  local available = {}
  for _, name in ipairs(names) do
    local linter = lint.linters[name]
    local cmd = linter and linter.cmd
    if type(cmd) == "function" then
      cmd = cmd()
    end
    if type(cmd) == "string" and vim.fn.executable(cmd) == 1 then
      if name == "phpcs" then
        vim.fn.system { cmd, "--version" }
        if vim.v.shell_error ~= 0 then
          goto continue
        end
      end
      table.insert(available, name)
    end
    ::continue::
  end
  return available
end

lint.linters_by_ft.php = executable_linter_names(lint.linters_by_ft.php)

local lint_group = vim.api.nvim_create_augroup("user_lint", { clear = true })

vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave" }, {
  group = lint_group,
  callback = function()
    require("lint").try_lint()
  end,
})
