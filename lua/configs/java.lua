-- Configuration Java : eclipse.jdt.ls via nvim-jdtls.
--
-- Tout ce qui touche à Java est regroupé ici :
--   - détection du JDK (JAVA_HOME, `java` du PATH, /usr/lib/jvm)
--   - chemins Mason (jdtls, java-debug-adapter, java-test)
--   - bundles DAP (java-debug + vscode-java-test)
--   - réglages eclipse.jdt.ls
--   - commandes et raccourcis

local M = {}

local mason_path = vim.fn.stdpath "data" .. "/mason"
local mason_bin = mason_path .. "/bin"

local function first_glob(pattern)
  return vim.fn.glob(pattern, true, true)[1]
end

local function is_dir(path)
  return path ~= nil and path ~= "" and vim.fn.isdirectory(path) == 1
end

local function is_file(path)
  return path ~= nil and path ~= "" and vim.fn.filereadable(path) == 1
end

-- ---------------------------------------------------------------------------
-- Détection des JDK
-- ---------------------------------------------------------------------------

-- Extrait le numéro de version d'un nom de répertoire de JDK.
-- Exemples : java-21-openjdk-amd64 -> 21, java-1.8.0_392 -> 8, openjdk-17 -> 17
local function version_from_dir(dir)
  local base = vim.fn.fnamemodify(dir, ":t")

  local v = base:match "java%-1%.(%d+)"
  if v then
    return tonumber(v), "JavaSE-1." .. v
  end

  v = base:match "java%-(%d+)"
    or base:match "openjdk%-(%d+)"
    or base:match "jdk%-(%d+)"
    or base:match "^jdk(%d+)"
  if v then
    return tonumber(v), "JavaSE-" .. v
  end

  return nil
end

-- Tous les JDK présents sur la machine, du plus récent au plus ancien.
-- C'est ce que l'on déclare dans `settings.java.configuration.runtimes` :
-- sans ça, eclipse.jdt.ls ne voit pas les JDK du projet et affiche
-- « Java XY language features are not available ».
function M.detect_runtimes()
  local candidates = {}

  for _, dir in ipairs(vim.fn.glob "/usr/lib/jvm/*", true, true) do
    table.insert(candidates, dir)
  end

  if vim.env.JAVA_HOME and vim.env.JAVA_HOME ~= "" then
    table.insert(candidates, vim.env.JAVA_HOME)
  end

  local runtimes = {}
  local seen = {}

  for _, dir in ipairs(candidates) do
    if is_dir(dir) then
      local version, name = version_from_dir(dir)
      if version and not seen[version] and is_file(dir .. "/bin/java") then
        seen[version] = true
        table.insert(runtimes, { version = version, name = name, path = dir })
      end
    end
  end

  table.sort(runtimes, function(a, b)
    return a.version > b.version
  end)

  return runtimes
end

-- Le JDK qui lance eclipse.jdt.ls : il exige Java 21 ou plus.
local function jdtls_java_binary(runtimes)
  for _, rt in ipairs(runtimes) do
    if rt.version >= 21 and vim.fn.executable(rt.path .. "/bin/java") == 1 then
      return rt.path .. "/bin/java"
    end
  end

  local java = vim.fn.exepath "java"
  return java ~= "" and java or "java"
end

-- ---------------------------------------------------------------------------
-- Chemins Mason
-- ---------------------------------------------------------------------------

local function jdtls_paths()
  local base = mason_path .. "/packages/jdtls"
  return {
    base = base,
    launcher = first_glob(base .. "/plugins/org.eclipse.equinox.launcher_*.jar"),
    config = nil,
  }
end

-- eclipse.jdt.ls fournit un répertoire de config par OS.
local function jdtls_config_dir(base)
  for _, name in ipairs { "config_linux", "config_mac", "config_win" } do
    local dir = base .. "/" .. name
    if is_dir(dir) then
      return dir
    end
  end

  return base .. "/config_linux"
end

-- ---------------------------------------------------------------------------
-- Bundles DAP (java-debug + vscode-java-test)
-- ---------------------------------------------------------------------------

local function dap_bundles()
  local bundles = {}

  -- Debugger for Java (vscode-java-debug)
  local debug_jar = first_glob(mason_path .. "/packages/java-debug-adapter/extension/server/com.microsoft.java.debug.plugin-*.jar")
  if debug_jar then
    table.insert(bundles, debug_jar)
  end

  -- vscode-java-test : permet de lancer/déboguer les tests JUnit
  local excluded = {
    "com.microsoft.java.test.runner-jar-with-dependencies.jar",
    "jacocoagent.jar",
  }

  for _, jar in ipairs(vim.fn.glob(mason_path .. "/packages/java-test/extension/server/*.jar", true, true)) do
    local name = vim.fn.fnamemodify(jar, ":t")
    if not vim.tbl_contains(excluded, name) then
      table.insert(bundles, jar)
    end
  end

  return bundles
end

-- ---------------------------------------------------------------------------
-- Racine du projet
-- ---------------------------------------------------------------------------

function M.root(bufnr)
  local markers = {
    "pom.xml",
    "mvnw",
    "build.gradle",
    "build.gradle.kts",
    "settings.gradle",
    "settings.gradle.kts",
    ".git",
  }

  local root = vim.fs.root(bufnr or 0, markers)
  if root then
    return root
  end

  local ok, jdtls_setup = pcall(require, "jdtls.setup")
  if ok and jdtls_setup.find_root then
    return jdtls_setup.find_root(markers)
  end

  return vim.fn.getcwd()
end

-- ---------------------------------------------------------------------------
-- Configuration eclipse.jdt.ls
-- ---------------------------------------------------------------------------

function M.config(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()

  local runtimes = M.detect_runtimes()
  local paths = jdtls_paths()
  local root_dir = M.root(bufnr)

  -- Un dossier de données par projet : sans ça, eclipse.jdt.ls stocke
  -- l'index dans $TMPDIR et réindexe tout à chaque reboot.
  local project_name = vim.fn.fnamemodify(root_dir, ":p:h:t")
  local workspace_dir = vim.fn.expand "~/.cache/jdtls/workspace/" .. project_name

  local bundles = dap_bundles()

  local config = {
    cmd = {
      jdtls_java_binary(runtimes),
      "-Declipse.application=org.eclipse.jdt.ls.core.id1",
      "-Dosgi.bundles.defaultStartLevel=4",
      "-Declipse.product=org.eclipse.jdt.ls.core.product",
      "-Dlog.protocol=true",
      "-Dlog.level=ALL",
      "-Xmx2g",
      "--add-modules=ALL-SYSTEM",
      "--add-opens",
      "java.base/java.util=ALL-UNNAMED",
      "--add-opens",
      "java.base/java.lang=ALL-UNNAMED",
      "-jar",
      paths.launcher,
      "-configuration",
      jdtls_config_dir(paths.base),
      "-data",
      workspace_dir,
    },

    root_dir = root_dir,

    settings = {
      java = {
        home = vim.env.JAVA_HOME,
        eclipse = { downloadSources = true },
        maven = {
          downloadSources = true,
          updateSnapshots = true,
        },
        configuration = {
          updateBuildConfiguration = "interactive",
          runtimes = runtimes,
        },
        implementationsCodeLens = { enabled = true },
        referencesCodeLens = { enabled = true },
        references = { includeDecompiledSources = true },
        signatureHelp = { enabled = true },
        format = { enabled = true },
        completion = {
          favoriteStaticMembers = {
            "org.junit.Assert.*",
            "org.junit.Assume.*",
            "org.junit.jupiter.api.Assertions.*",
            "org.junit.jupiter.api.Assumptions.*",
            "org.junit.jupiter.api.DynamicContainer.*",
            "org.junit.jupiter.api.DynamicTest.*",
            "org.mockito.Mockito.*",
            "org.mockito.ArgumentMatchers.*",
            "java.util.Objects.requireNonNull",
            "java.util.Objects.requireNonNullElse",
          },
          importOrder = {
            "java",
            "javax",
            "com",
            "org",
          },
        },
        sources = {
          organizeImports = {
            starThreshold = 9999,
            staticStarThreshold = 9999,
          },
        },
        codeGeneration = {
          toString = {
            template = "${object.className}{${member.name()}=${member.value}, ${otherMembers}}",
          },
          useBlocks = true,
        },
      },
    },

    init_options = {
      bundles = bundles,
    },
  }

  -- `home` doit pointer vers un vrai JDK : JAVA_HOME s'il est valide,
  -- sinon le JDK le plus récent détecté.
  local java_home = vim.env.JAVA_HOME
  if not (java_home and java_home ~= "" and is_file(java_home .. "/bin/java")) then
    java_home = runtimes[1] and runtimes[1].path or nil
  end
  config.settings.java.home = java_home

  return config
end

-- ---------------------------------------------------------------------------
-- Démarrage
-- ---------------------------------------------------------------------------

--- Vérifie que tout le nécessaire est présent (jdtls installé par Mason,
--- un JDK détecté). Retourne true, ou false + le motif de l'échec.
function M.available()
  local paths = jdtls_paths()

  if not paths.launcher then
    return false, "jdtls n'est pas installé (Mason : jdtls)"
  end

  if not vim.fn.executable "java" and not M.detect_runtimes()[1] then
    return false, "aucun JDK détecté (JAVA_HOME ou /usr/lib/jvm)"
  end

  return true
end

--- Démarre eclipse.jdt.ls (ou s'attache au client existant pour ce projet).
--- @param bufnr integer|nil
function M.start(bufnr)
  local ok, reason = M.available()
  if not ok then
    vim.notify("Java: " .. reason, vim.log.levels.WARN)
    return
  end

  local jdtls = require "jdtls"
  local config = M.config(bufnr)

  -- `dap = {...}` enregistre l'adaptateur DAP "java" et active la découverte
  -- automatique des classes main (via dap.providers.configs.jdtls).
  jdtls.start_or_attach(config, {
    dap = { hotcodereplace = "auto" },
  })
end

return M
