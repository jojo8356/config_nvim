-- Java : eclipse.jdt.ls (nvim-jdtls) + Maven + debug.
--
-- La configuration du serveur est dans lua/configs/java.lua (détection du JDK,
-- bundles DAP, réglages eclipse.jdt.ls). Ce fichier ne fait que brancher les
-- raccourcis et les commandes.

local jdtls = require "jdtls"
local maven = require "configs.maven"
local java = require "configs.java"

local opts = { buffer = 0, silent = true }

local function with_opts(desc)
  return vim.tbl_extend("force", opts, { desc = desc })
end

-- Démarre / rattache eclipse.jdt.ls pour le buffer courant.
java.start(0)

-- ---------------------------------------------------------------------------
-- Raccourcis LSP / refactoring (fournis par nvim-jdtls)
-- ---------------------------------------------------------------------------

vim.keymap.set("n", "<leader>jo", jdtls.organize_imports, with_opts "Java: organize imports")
vim.keymap.set("n", "<leader>jv", jdtls.extract_variable, with_opts "Java: extract variable")
vim.keymap.set("v", "<leader>jv", function()
  jdtls.extract_variable(true)
end, with_opts "Java: extract variable")
vim.keymap.set("n", "<leader>jc", jdtls.extract_constant, with_opts "Java: extract constant")
vim.keymap.set("v", "<leader>jc", function()
  jdtls.extract_constant(true)
end, with_opts "Java: extract constant")
vim.keymap.set("v", "<leader>jm", function()
  jdtls.extract_method(true)
end, with_opts "Java: extract method")

-- Tests
vim.keymap.set("n", "<leader>jt", jdtls.test_nearest_method, with_opts "Java: test nearest method")
vim.keymap.set("n", "<leader>jT", jdtls.test_class, with_opts "Java: test class")

-- Génération de tests (vscode-java-test) : crée un squelette de test JUnit
-- pour la classe courante et saute vers le fichier correspondant.
vim.keymap.set("n", "<leader>jg", function()
  require("jdtls.tests").generate()
end, with_opts "Java: generate test")

-- Naviguer entre le test et le code testé
vim.keymap.set("n", "<leader>js", function()
  require("jdtls.tests").goto_subjects()
end, with_opts "Java: go to subject")

-- ---------------------------------------------------------------------------
-- Maven
-- ---------------------------------------------------------------------------

vim.keymap.set("n", "<leader>mr", maven.exec_main, with_opts "Maven: run exec:java")
vim.keymap.set("n", "<leader>mt", function()
  maven.run_goal "test"
end, with_opts "Maven: test")
vim.keymap.set("n", "<leader>mp", function()
  maven.run_goal "package"
end, with_opts "Maven: package")
vim.keymap.set("n", "<leader>mv", function()
  maven.run_goal "verify"
end, with_opts "Maven: verify")
vim.keymap.set("n", "<leader>md", function()
  maven.run_goal "dependency:tree"
end, with_opts "Maven: dependency tree")
vim.keymap.set("n", "<leader>mu", "<cmd>JdtUpdateConfig<cr>", with_opts "Java: update Maven config")

-- ---------------------------------------------------------------------------
-- Debug
-- ---------------------------------------------------------------------------

vim.keymap.set("n", "<leader>jd", function()
  local ok, dap = pcall(require, "dap")
  if ok then
    dap.continue()
  else
    print "nvim-dap non installé"
  end
end, with_opts "Java: debug")
