-- Banc de test : stub minimal de l'API Neovim pour exécuter la logique
-- pure des nouveaux modules (hors Neovim réel).
--
-- Usage : lua test/stubs/run.lua   (exécuté avec lupa depuis Python)

local M = {}

-- ---------------------------------------------------------------------------
-- Stub de `vim`
-- ---------------------------------------------------------------------------

local function split(str, sep)
  local out = {}
  for part in string.gmatch(str, "([^" .. sep .. "]+)") do
    out[#out + 1] = part
  end
  return out
end

local function normalize(path)
  return (path:gsub("//+", "/"))
end

local stub
stub = {
  fn = {},
  api = {},
  uv = {
    fs_realpath = function(path)
      return path
    end,
  },
  fs = {
    dirname = function(path)
      return path:match "(.*)/[^/]+$" or path
    end,
    normalize = normalize,
    root = function(bufnr, markers)
      return stub._root
    end,
  },
  tbl = {
    contains = function(t, v)
      for _, x in ipairs(t) do
        if x == v then
          return true
        end
      end
      return false
    end,
    extend = function(dst, src)
      for _, v in ipairs(src) do
        dst[#dst + 1] = v
      end
      return dst
    end,
    map = function(fn, t)
      local out = {}
      for i, v in ipairs(t) do
        out[i] = fn(v)
      end
      return out
    end,
  },
  tbl_extend = function(_, dst, src)
    local out = {}
    for k, v in pairs(dst or {}) do
      out[k] = v
    end
    for k, v in pairs(src or {}) do
      out[k] = v
    end
    return out
  end,
  list_extend = function(dst, src)
    for _, v in ipairs(src) do
      dst[#dst + 1] = v
    end
    return dst
  end,
  log = { levels = { WARN = 2, ERROR = 1, INFO = 3 } },
  notify = function(msg)
    M.notified = M.notified or {}
    M.notified[#M.notified + 1] = msg
  end,
  keymap = { set = function() end },
  opt_local = setmetatable({}, {
    __newindex = function(t, k, v)
      rawset(t, k, v)
    end,
  }),
  inspect = function(v)
    return type(v)
  end,
  _root = nil,
  env = {},
}

stub.fn.stdpath = function(what)
  if what == "data" then
    return "/tmp/nvim-data"
  end
  return "/tmp/nvim-" .. what
end

stub.fn.expand = function(s)
  if s == "~/.cache/jdtls/workspace/" then
    return "/tmp/cache/jdtls/workspace/"
  end
  return s
end

stub.fn.glob = function(pattern, list, all)
  return stub._glob[pattern] or {}
end

stub.fn.isdirectory = function(p)
  return stub._dirs[p] and 1 or 0
end

stub.fn.filereadable = function(p)
  return stub._files[p] and 1 or 0
end

stub.fn.executable = function(p)
  return stub._execs[p] and 1 or 0
end

stub.fn.exepath = function(p)
  return stub._execs[p] and p or ""
end

stub.fn.fnamemodify = function(p, mods)
  if mods == ":t" then
    return p:match "([^/]+)$" or p
  end
  if mods == ":p:h" then
    return p:match "(.*)/[^/]+$" or p
  end
  if mods == ":r" then
    return (p:gsub("%.[^.]+$", ""))
  end
  return p
end

stub.fn.shellescape = function(s)
  return "'" .. s .. "'"
end

stub.fn.fnameescape = function(s)
  return s
end

stub.cmd = function(c)
  M.commands_run = M.commands_run or {}
  M.commands_run[#M.commands_run + 1] = c
end

stub.fn.termopen = function(cmd, opts)
  M.terms = M.terms or {}
  M.terms[#M.terms + 1] = { cmd = cmd, opts = opts }
end

stub.fn.input = function()
  return ""
end

stub.fn.system = function()
  return ""
end

stub.fn.tempname = function()
  return "/tmp/nvim-tmp-1234"
end

stub.fn.expand_ = nil

stub.api.nvim_create_user_command = function(name, fn, opts)
  M.commands[name] = fn
end

stub.api.nvim_create_augroup = function()
  return 1
end

stub.api.nvim_create_autocmd = function()
  return 1
end

stub.api.nvim_get_current_buf = function()
  return 0
end

stub.api.nvim_buf_get_name = function()
  return "/tmp/proj/main.c"
end

stub.api.nvim_win_get_cursor = function()
  return { 1, 0 }
end

stub.api.nvim_buf_is_valid = function()
  return true
end

stub.api.nvim_echo = function() end

stub.bo = { filetype = "c" }
stub.v = { shell_error = 0 }

M.commands = {}
M.stub = stub
M.split = split

-- ---------------------------------------------------------------------------
-- Chargement des modules testés
-- ---------------------------------------------------------------------------

package.path = "./lua/?.lua;./lua/?/init.lua;./ftplugin/?.lua;" .. package.path

_G.vim = stub

local function check(name, ok, detail)
  M.results = M.results or {}
  M.results[#M.results + 1] = { name = name, ok = ok, detail = detail }
  print((ok and "  OK   " or "  FAIL ") .. name .. (detail and (" — " .. detail) or ""))
end

print "== lua/configs/java.lua =="

-- Test de la détection de version de JDK via les chemins publics.
do
  local java = require "configs.java"

  -- detect_runtimes : on prépare un faux système de fichiers.
  stub._dirs = {
    ["/usr/lib/jvm/java-21-openjdk-amd64"] = true,
    ["/usr/lib/jvm/java-17-openjdk-amd64"] = true,
    ["/usr/lib/jvm/java-1.8.0_392"] = true,
  }
  stub._files = {
    ["/usr/lib/jvm/java-21-openjdk-amd64/bin/java"] = true,
    ["/usr/lib/jvm/java-17-openjdk-amd64/bin/java"] = true,
    ["/usr/lib/jvm/java-1.8.0_392/bin/java"] = true,
  }
  stub._glob = {
    ["/usr/lib/jvm/*"] = {
      "/usr/lib/jvm/java-21-openjdk-amd64",
      "/usr/lib/jvm/java-17-openjdk-amd64",
      "/usr/lib/jvm/java-1.8.0_392",
    },
  }

  local runtimes = java.detect_runtimes()
  check("detect_runtimes : 3 JDK détectés", #runtimes == 3, "trouvé " .. #runtimes)
  check(
    "detect_runtimes : tri décroissant (21 d'abord)",
    runtimes[1] and runtimes[1].version == 21,
    runtimes[1] and runtimes[1].name or "nil"
  )
  check(
    "detect_runtimes : Java 8 nommé JavaSE-1.8",
    runtimes[3] and runtimes[3].name == "JavaSE-1.8",
    runtimes[3] and runtimes[3].name or "nil"
  )
end

print "== ftplugin/c.lua =="

do
  stub._root = "/tmp/proj"
  stub._dirs = { ["/tmp/proj"] = true, ["/tmp/proj/build"] = true }
  stub._files = { ["/tmp/proj/build/compile_commands.json"] = true, ["/tmp/proj/CMakeLists.txt"] = true }

  local ok, err = pcall(dofile, "ftplugin/c.lua")
  check("ftplugin/c.lua se charge sans erreur", ok, ok and nil or tostring(err))

  if ok then
    check("commandes C enregistrées", M.commands.CBuild ~= nil and M.commands.CTest ~= nil and M.commands.CRun ~= nil)
  end
end

print "== comportement =="

do
  -- C : projet Makefile -> CBuild doit lancer make
  stub._root = "/tmp/proj2"
  stub._dirs = { ["/tmp/proj2"] = true }
  stub._files = { ["/tmp/proj2/Makefile"] = true }
  M.terms = {}
  M.commands.CBuild()
  check(
    "CBuild : lance make sur un projet Makefile",
    M.terms and M.terms[1] and M.terms[1].cmd == "make",
    M.terms and M.terms[1] and M.terms[1].cmd or "aucun terminal"
  )

  -- C : projet CMake -> CBuild doit lancer cmake --build
  stub._root = "/tmp/proj3"
  stub._dirs = { ["/tmp/proj3"] = true, ["/tmp/proj3/build"] = true }
  stub._files = { ["/tmp/proj3/CMakeLists.txt"] = true }
  M.terms = {}
  M.commands.CBuild()
  check(
    "CBuild : lance cmake --build sur un projet CMake",
    M.terms and M.terms[1] and M.terms[1].cmd:find "cmake %-%-build" ~= nil,
    M.terms and M.terms[1] and M.terms[1].cmd or "aucun terminal"
  )

  -- C : tests -> ctest sur un projet CMake
  M.terms = {}
  M.commands.CTest()
  check(
    "CTest : lance ctest sur un projet CMake",
    M.terms and M.terms[1] and M.terms[1].cmd:find "ctest" ~= nil,
    M.terms and M.terms[1] and M.terms[1].cmd or "aucun terminal"
  )

  -- C : configure doit exporter compile_commands.json
  M.terms = {}
  M.commands.CConfigure()
  check(
    "CConfigure : exporte compile_commands.json",
    M.terms and M.terms[1] and M.terms[1].cmd:find "CMAKE_EXPORT_COMPILE_COMMANDS=1" ~= nil,
    M.terms and M.terms[1] and M.terms[1].cmd or "aucun terminal"
  )
end

do
  -- Java : jdtls absent -> available() doit le signaler
  stub._glob = {}
  local java = require "configs.java"
  local ok, reason = java.available()
  check("Java : signale l'absence de jdtls", ok == false and reason ~= nil, tostring(reason))

  -- Java : avec jdtls installé -> available() renvoie true
  stub._glob = {
    ["/tmp/nvim-data/mason/packages/jdtls/plugins/org.eclipse.equinox.launcher_*.jar"] = {
      "/tmp/nvim-data/mason/packages/jdtls/plugins/org.eclipse.equinox.launcher_1.0.0.jar",
    },
  }
  stub._execs = { ["java"] = 1 }
  local ok2 = java.available()
  check("Java : disponible quand jdtls est installé", ok2 == true, tostring(ok2))

  -- La config générée doit contenir un binaire java et le launcher
  stub._dirs = {
    ["/usr/lib/jvm/java-21-openjdk-amd64"] = true,
  }
  stub._files = {
    ["/usr/lib/jvm/java-21-openjdk-amd64/bin/java"] = true,
  }
  stub._glob = {
    ["/usr/lib/jvm/*"] = { "/usr/lib/jvm/java-21-openjdk-amd64" },
    ["/tmp/nvim-data/mason/packages/jdtls/plugins/org.eclipse.equinox.launcher_*.jar"] = {
      "/tmp/nvim-data/mason/packages/jdtls/plugins/org.eclipse.equinox.launcher_1.0.0.jar",
    },
  }
  local config = java.config(0)
  check("Java : config.cmd contient le launcher jdtls", config.cmd ~= nil and #config.cmd > 0)
  check("Java : config.root_dir défini", config.root_dir ~= nil, tostring(config.root_dir))
  check(
    "Java : runtimes déclarés pour eclipse.jdt.ls",
    config.settings.java.configuration.runtimes ~= nil
      and #config.settings.java.configuration.runtimes >= 1,
    config.settings.java.configuration.runtimes
      and config.settings.java.configuration.runtimes[1].name or "aucun"
  )
end

print ""
local failed = 0
for _, r in ipairs(M.results or {}) do
  if not r.ok then
    failed = failed + 1
  end
end
print(failed == 0 and "✅ tous les tests passent" or ("❌ " .. failed .. " test(s) en échec"))

return failed == 0
