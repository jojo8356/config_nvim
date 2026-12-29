-- ~/.config/nvim/lua/configs/lspconfig.lua
-- Configuration pour NvChad et Neovim 0.12+

require("nvchad.configs.lspconfig").defaults()

local mason_bin = vim.fn.stdpath "data" .. "/mason/bin"

local capabilities = vim.lsp.protocol.make_client_capabilities()
local has_cmp, cmp_nvim_lsp = pcall(require, "cmp_nvim_lsp")

if has_cmp then
  capabilities = cmp_nvim_lsp.default_capabilities(capabilities)
end

-- nvim-ufo : la config minimale de sa doc demande d'annoncer la capacité
-- `foldingRange` aux serveurs LSP. Sans ça, le provider 'lsp' de ufo ne
-- renvoie aucune range de pli et il retombe sur le provider 'indent'
-- (approximatif). (lua/plugins/init.lua -> nvim-ufo)
capabilities.textDocument = capabilities.textDocument or {}
capabilities.textDocument.foldingRange = {
  dynamicRegistration = false,
  lineFoldingOnly = true,
}

local function mason_executable(name)
  return mason_bin .. "/" .. name
end

local python_root_markers = {
  "pyproject.toml",
  "setup.py",
  "setup.cfg",
  "requirements.txt",
  "pyrightconfig.json",
  ".git",
}

-- La nouvelle API root_dir reçoit le numéro du buffer et une callback.
local function python_root_dir(bufnr, on_dir)
  local root = vim.fs.root(bufnr, python_root_markers) or vim.fn.getcwd()
  on_dir(root)
end

local function setup_server(name, options)
  options = options or {}
  options.capabilities = vim.tbl_deep_extend("force", {}, capabilities, options.capabilities or {})

  vim.lsp.config(name, options)
  vim.lsp.enable(name)
end

local function setup_lsp()
  -- PHP : refactorings et actions de code.
  setup_server("phpactor", {
    cmd = { mason_executable "phpactor", "language-server" },
    filetypes = { "php" },
    root_markers = {
      "composer.json",
      ".phpactor.json",
      ".phpactor.yml",
      ".git",
    },
  })

  -- PHP : intelephense volontairement désactivé.
  -- On garde phpactor SEUL comme LSP PHP : deux LSP PHP actifs en même temps
  -- (intelephense + phpactor) surcharge le CPU (intelephense ~130 % CPU dans
  -- l'audit). Réactive-le si tu préfères intelephense à la place de phpactor.
  -- if vim.fn.executable(mason_executable "intelephense") == 1 then
  --   setup_server("intelephense", {
  --     cmd = { mason_executable "intelephense", "--stdio" },
  --     filetypes = { "php" },
  --     root_markers = { "composer.json", ".git" },
  --     init_options = { licenceKey = vim.env.INTELEPHENSE_LICENSE_KEY },
  --     settings = { intelephense = { diagnostics = { enable = true } } },
  --   })
  -- end

  -- HTML.
  setup_server("html", {
    cmd = {
      "/home/jojokes/.local/share/pnpm/vscode-html-language-server",
      "--stdio",
    },
    filetypes = {
      "html",
      "templ",
      "htmldjango",
    },
  })

  -- CSS.
  setup_server("cssls", {
    cmd = {
      "/home/jojokes/.local/share/pnpm/vscode-css-language-server",
      "--stdio",
    },
    filetypes = {
      "css",
      "scss",
      "less",
    },
  })

  -- Tailwind CSS.
  setup_server("tailwindcss", {
    cmd = {
      "tailwindcss-language-server",
      "--stdio",
    },
    filetypes = {
      "html",
      "css",
      "javascriptreact",
      "typescriptreact",
      "vue",
      "svelte",
    },
    root_markers = {
      "tailwind.config.js",
      "tailwind.config.ts",
      "postcss.config.js",
      ".git",
    },
  })

  -- JavaScript et TypeScript.
  setup_server("ts_ls", {
    cmd = {
      "typescript-language-server",
      "--stdio",
    },
    filetypes = {
      "typescript",
      "typescriptreact",
      "javascript",
      "javascriptreact",
      "typescript.tsx",
    },
    root_markers = {
      "tsconfig.json",
      "jsconfig.json",
      "package.json",
      ".git",
    },
  })

  -- Python : analyse statique et autocomplétion.
  setup_server("basedpyright", {
    cmd = {
      mason_executable "basedpyright-langserver",
      "--stdio",
    },
    filetypes = { "python" },
    root_dir = python_root_dir,
    settings = {
      basedpyright = {
        analysis = {
          autoImportCompletions = true,
          autoSearchPaths = true,
          diagnosticMode = "openFilesOnly",
          typeCheckingMode = "standard",
          useLibraryCodeForTypes = true,
        },
      },
    },
  })

  -- Python : lint avec Ruff.
  setup_server("ruff", {
    cmd = {
      mason_executable "ruff",
      "server",
    },
    filetypes = { "python" },
    root_dir = python_root_dir,
    settings = {
      ruff = {
        lint = {
          enable = true,
        },
      },
    },
    on_attach = function(client)
      client.server_capabilities.documentFormattingProvider = false
      client.server_capabilities.documentRangeFormattingProvider = false
    end,
  })

  -- SQL.
  setup_server("sqls", {
    cmd = { mason_executable "sqls" },
    filetypes = {
      "sql",
      "mysql",
      "plpgsql",
    },
    root_markers = { ".git" },
  })

  -- Dart et Flutter.
  setup_server("dartls", {
    cmd = {
      "/home/jojokes/Applications/flutter/bin/dart",
      "language-server",
      "--protocol=lsp",
    },
    filetypes = { "dart" },
    root_markers = {
      "pubspec.yaml",
      ".git",
    },
  })

  -- C / C++ : clangd.
  -- Le serveur a besoin de savoir comment chaque fichier est compilé :
  -- il cherche `compile_commands.json` (généré par CMake avec
  -- -DCMAKE_EXPORT_COMPILE_COMMANDS=1) puis `compile_flags.txt`, en remontant
  -- depuis le fichier vers la racine du projet.
  setup_server("clangd", {
    cmd = {
      mason_executable "clangd",
      -- Indexation en arrière-plan : on limite la priorité pour ne pas
      -- saturer le CPU comme le faisaient les LSP PHP.
      "-j=2",
      "--background-index-priority=low",
      -- Ne pas proposer d'insérer les #include automatiquement.
      "--header-insertion=never",
      -- Permet à clangd d'interroger le vrai compilateur pour trouver
      -- les chemins d'inclusion de la bibliothèque standard.
      "--query-driver=/usr/bin/cc,/usr/bin/gcc,/usr/bin/g++,/usr/bin/clang,/usr/bin/clang++",
    },
    filetypes = {
      "c",
      "cpp",
      "objc",
      "objcpp",
      "cuda",
    },
    root_markers = {
      ".clangd",
      ".clang-tidy",
      ".clang-format",
      "compile_commands.json",
      "compile_flags.txt",
      "configure.ac",
      ".git",
    },
    init_options = {
      -- Utilisé seulement si aucune base de compilation n'est trouvée.
      fallbackFlags = { "-std=c11" },
    },
  })

  -- CMake : LSP pour CMakeLists.txt (complétion des commandes et variables).
  setup_server("neocmake", {
    cmd = { mason_executable "neocmakelsp", "stdio" },
    filetypes = { "cmake" },
    root_markers = {
      "CMakeLists.txt",
      ".neocmake.toml",
      ".git",
    },
  })

  -- Emmet.
  if vim.fn.executable "emmet-language-server" == 1 then
    setup_server("emmet_language_server", {
      cmd = {
        "emmet-language-server",
        "--stdio",
      },
      filetypes = {
        "css",
        "eruby",
        "html",
        "htmldjango",
        "javascriptreact",
        "less",
        "pug",
        "sass",
        "scss",
        "typescriptreact",
        "php",
      },
      root_markers = {
        "package.json",
        ".git",
      },
      workspace_required = false,
      init_options = {
        -- PHP utilise la syntaxe Emmet HTML pour les abréviations.
        includeLanguages = { php = "html" },
      },
    })
  end
end

setup_lsp()

-- Substitute.
require("substitute").setup()

-- Déplacement de lignes, blocs et mots.
require("move").setup {
  line = {
    enable = true,
    indent = true,
  },
  block = {
    enable = true,
    indent = true,
  },
  word = {
    enable = true,
  },
  char = {
    enable = false,
  },
}

-- Fermeture automatique des balises.
require("ts-autotag").setup {
  opening_node_types = {
    "tag_start",
    "STag",
    "start_tag",
    "jsx_opening_element",
  },
  identifier_node_types = {
    "tag_name",
    "erroneous_end_tag_name",
    "Name",
    "member_expression",
    "identifier",
    "element_identifier",
  },
  disable_in_macro = true,
  filetypes = {
    "typescript",
    "javascript",
    "typescriptreact",
    "javascriptreact",
    "xml",
    "html",
    "templ",
    "php",
  },
  auto_close = {
    enabled = true,
  },
  auto_rename = {
    enabled = false,
    closing_node_types = {
      "jsx_closing_element",
      "ETag",
      "end_tag",
      "erroneous_end_tag",
      "tag_end",
    },
  },
}
