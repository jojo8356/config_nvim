-- Liste unique pour l'installation et la mise à jour des parseurs.
-- Les filetypes React sont mappés plus bas vers javascript et tsx.
local treesitter_parsers = {
  "bash",
  "c",
  "css",
  "dart",
  "html",
  "java",
  "javascript",
  "json",
  "lua",
  "php",
  "phpdoc",
  "python",
  "scss",
  "sql",
  "typescript",
  "tsx",
  "vim",
  "vimdoc",
  "xml",
  "yaml",
}

return {
  {
    -- Permet au snippet getBufferName de s'étendre dès la dernière lettre.
    "L3MON4D3/LuaSnip",
    opts = {
      history = true,
      updateevents = "TextChanged,TextChangedI",
      enable_autosnippets = true,
    },
  },

  {
    "stevearc/conform.nvim",
    -- NvChad active le lazy-loading par défaut : sans ce chargement explicite,
    -- l'autocommande BufWritePre de format_on_save n'est pas enregistrée.
    lazy = false,
    opts = require "configs.conform",
  },

  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    config = function()
      require "configs.lspconfig"
    end,
  },

  {
    "romus204/referencer.nvim",
    config = function()
      require("referencer").setup()
    end,
  },
  {
    -- Branche `main` : la branche `master` est gelée et n'est PAS supportée
    -- par Neovim 0.12 (elle exige 0.10/0.11). La branche `main` est une
    -- réécriture complète : plus de `nvim-treesitter.configs`, plus de
    -- `ensure_installed`, plus de module `textobjects` (plugin séparé).
    -- Le repli master ci-dessous sert uniquement à ne pas bloquer le
    -- démarrage pendant la migration d'un ancien checkout.
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    -- :TSUpdate sans argument parcourt aussi les anciens parseurs master
    -- encore présents ; limiter la liste évite les avertissements React.
    build = ":TSUpdate " .. table.concat(treesitter_parsers, " "),
    -- NvChad v2.5 fournit encore les options ensure_installed de master.
    -- On les écarte : la configuration ci-dessous est celle de main.
    opts = function()
      return {}
    end,

    config = function()
      -- Thème NvChad (syntaxe treesitter). Ne pas charger : ce dofile est
      -- normalement fait par la config treesitter de NvChad, mais celle-ci
      -- n'est pas exécutée ici (notre spec gagne sur celle de NvChad).
      local ts_syntax = vim.g.base46_cache .. "treesitter"
      if vim.fn.filereadable(ts_syntax) == 1 then
        dofile(ts_syntax)
      end

      local ts = require "nvim-treesitter"
      local is_main = type(ts.install) == "function"

      if is_main then
        ts.setup {
          install_dir = vim.fn.stdpath "data" .. "/site",
        }
      end

      local parsers = treesitter_parsers

      if is_main then
        -- Installation asynchrone : ne bloque pas le démarrage de Neovim.
        -- ⚠️ La branche `main` compile les parseurs avec la CLI `tree-sitter`
        -- (>= 0.26.1, installée via le gestionnaire de paquets du système, pas
        -- via npm). Sans elle, l'installation des parseurs échoue.
        ts.install(parsers)
      else
        -- Un checkout master peut subsister après une migration. Son API
        -- native évite alors de bloquer le démarrage ; le spec force main et
        -- :Lazy sync permet de terminer la migration.
        require("nvim-treesitter.configs").setup {
          ensure_installed = parsers,
          auto_install = true,
          highlight = { enable = false },
        }
        vim.notify(
          "nvim-treesitter est encore sur master ; exécutez :Lazy sync pour passer à main.",
          vim.log.levels.WARN,
          { title = "nvim-treesitter" }
        )
      end

      -- Les filetypes React ne sont pas les noms des parseurs à installer.
      local filetype_parsers = {
        javascriptreact = "javascript",
        typescriptreact = "tsx",
        ["typescript.tsx"] = "tsx",
        jsx = "javascript",
      }

      -- Noms de parseurs sur lesquels on active le surlignage / l'indentation.
      local ts_langs = {
        bash = true,
        c = true,
        css = true,
        dart = true,
        html = true,
        java = true,
        javascript = true,
        json = true,
        lua = true,
        php = true,
        phpdoc = true,
        python = true,
        scss = true,
        sql = true,
        tsx = true,
        typescript = true,
        vim = true,
        xml = true,
        yaml = true,
      }

      -- Un langage ouvert pour la première fois voit son parseur installé
      -- (équivalent de l'ancien `auto_install = true`). Une seule tentative
      -- par langage et par session.
      local attempted = {}

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true }),
        callback = function(args)
          local ft = vim.bo[args.buf].filetype
          if ft == "" then
            return
          end

          local lang = filetype_parsers[ft]
            or vim.treesitter.language.get_lang(ft)
            or ft

          -- master n'est pas compatible avec Neovim 0.12 : ne pas démarrer
          -- son highlighter pendant la migration vers main.
          if not is_main then
            pcall(vim.treesitter.stop, args.buf)
            return
          end

          if not ts_langs[lang] then
            return
          end

          if not attempted[lang] then
            attempted[lang] = true
            if not pcall(vim.treesitter.get_parser, args.buf, lang) then
              ts.install { lang }
            end
          end

          -- Surlignage : fourni par Neovim lui-même (vim.treesitter.start).
          pcall(vim.treesitter.start, args.buf, lang)

          -- Indentation treesitter : uniquement pour les langages qui
          -- fournissent des requêtes d'indentation (indents.scm).
          if #vim.api.nvim_get_runtime_file("queries/" .. lang .. "/indents.scm", false) > 0 then
            -- Les deux branches exposent get_indent(lnum) dans ce module.
            vim.bo[args.buf].indentexpr =
              "v:lua.require'nvim-treesitter.indent'.get_indent(vim.v.lnum)"
          end
        end,
      })
    end,
  },
  {
    -- Le module `textobjects` a été retiré de nvim-treesitter sur la branche
    -- `main` : il vit désormais dans ce plugin séparé (branches compatibles
    -- entre elles : nvim-treesitter `main` + nvim-treesitter-textobjects `main`).
    "nvim-treesitter/nvim-treesitter-textobjects",
    branch = "main",
    dependencies = { { "nvim-treesitter/nvim-treesitter", branch = "main" } },

    config = function()
      require("nvim-treesitter-textobjects").setup {
        select = {
          lookahead = true,
        },
      }

      local select = require "nvim-treesitter-textobjects.select"

      -- Sur la branche `main`, les captures `@tag.*` n'existent plus : on
      -- utilise des captures réellement présentes dans les requêtes.
      --   a = around (avec les bords), i = inner (sans les bords).
      local objects = {
        { "a f", "i f", "@function.outer", "@function.inner" },
        { "a c", "i c", "@class.outer", "@class.inner" },
        { "a p", "i p", "@parameter.outer", "@parameter.inner" },
        { "a b", "i b", "@block.outer", "@block.inner" },
        { "a l", "i l", "@loop.outer", "@loop.inner" },
        { "a m", "i m", "@comment.outer", "@comment.inner" },
        -- ancien « a t » / « i t » (@tag.*, inexistant en amont) : on le garde
        -- sur la classe / le type, qui est l'équivalent le plus proche.
        { "a t", "i t", "@class.outer", "@class.inner" },
      }

      for _, obj in ipairs(objects) do
        local outer_key, inner_key, outer, inner = obj[1], obj[2], obj[3], obj[4]

        vim.keymap.set({ "x", "o" }, outer_key, function()
          pcall(select.select_textobject, outer, "textobjects")
        end, { desc = "Select " .. outer })

        vim.keymap.set({ "x", "o" }, inner_key, function()
          pcall(select.select_textobject, inner, "textobjects")
        end, { desc = "Select " .. inner })
      end
    end,
  },
  {
    "kevinhwang91/nvim-ufo",

    main = "ufo",
    lazy = false,

    dependencies = {
      "kevinhwang91/promise-async",
    },

    -- FIX <leader>z : sans `opts` NI `config`, lazy.nvim n'appelle jamais
    -- `require('ufo').setup()` (lazy/core/loader.lua : `if plugin.config or
    -- plugin.opts then M.config(plugin)`). ufo restait donc totalement inactif :
    -- aucun pli n'était créé et `<leader>z` (`za`) renvoyait "E490: No fold found".
    -- `opts = {}` suffit à ce que lazy appelle setup() avec les réglages par
    -- défaut de ufo (providers 'lsp' + fallback 'indent', foldtext par défaut).
    -- Les options minimales de la doc ufo (foldlevel/foldlevelstart/foldenable)
    -- sont dans lua/options.lua.
    opts = {},

    keys = {
      {
        "zR",
        function()
          require("ufo").openAllFolds()
        end,
        desc = "Ouvrir tous les plis",
      },
      {
        "zM",
        function()
          require("ufo").closeAllFolds()
        end,
        desc = "Fermer tous les plis",
      },
      {
        "<leader>z",
        "za",
        desc = "Ouvrir/fermer le pli",
      },
    },
  },
  {
    "rmagatti/auto-session",
    lazy = false,

    opts = {
      auto_save = true,
      -- Retrouver le workspace du dossier courant, sans ouvrir la dernière session
      -- d'un autre projet au démarrage.
      auto_restore = true,
      auto_restore_last_session = false,
      -- Sauvegarder le dossier courant puis restaurer celui où l'on change de dossier.
      cwd_change_handling = true,
      args_allow_files_auto_save = true,
      suppressed_dirs = { "~/", "~/Projects", "~/Downloads", "/" },
      save_extra_data = require("configs.session").save_extra_data,
      restore_extra_data = require("configs.session").restore_extra_data,
    },
  },
  {
    "mattn/emmet-vim",
    ft = { "html", "php" },
    init = function()
      vim.g.user_emmet_settings = {
        php = { extends = "html" },
      }
    end,
  },
  {
    "gbprod/substitute.nvim",
    opts = {},
  },
  {
    "tpope/vim-fugitive",
    cmd = { "G", "Git", "Gdiffsplit", "Gread", "Gwrite", "Ggrep", "GMove", "GDelete", "GBrowse" },
  },
  {
    "hrsh7th/nvim-cmp",
    dependencies = {
      { "roobert/tailwindcss-colorizer-cmp.nvim", config = true },
    },
  },
  {
    -- Pin précédent (commit ancien "compat 0.10.x") retiré : tu es en Neovim
    -- 0.12, utilise la dernière version de la branche master.
    "nvim-telescope/telescope.nvim",
  },
  {
    "williamboman/mason.nvim",
    lazy = false,
    config = function()
      require("mason").setup()

      -- packages à installer automatiquement
      local ensure_installed = {
        "prettier",
        "prettierd",
        "emmet-language-server",
        "lua-language-server",
        "typescript-language-server",

        "jdtls",
        "java-debug-adapter",
        "java-test",
        "google-java-format",
        "stylua",
        "eslint_d",
        "black",
        "ruff",
        "mypy",
        "basedpyright",
        "debugpy",
        "sqls",
        "sql-formatter",
        "composer",
        "phpactor",
        -- Installé mais LSP désactivé par défaut dans configs/lspconfig.lua
        -- (intelephense + phpactor en même temps = surcharge CPU).
        "intelephense",
        "php-cs-fixer",
        "phpstan",
        "phpcs",
        "php-debug-adapter",

        -- C / C++ : LSP, formatage, lint, debug et build.
        "clangd",
        "clang-format",
        "clang-tidy",
        "codelldb",
        "cmake",
        "neocmakelsp",
      }

      local mr = require "mason-registry"
      for _, pkg in ipairs(ensure_installed) do
        local ok, p = pcall(mr.get_package, pkg)
        if ok and not p:is_installed() then
          p:install()
        end
      end
    end,
  },
  {
    "fedepujol/move.nvim",
    opts = {
      --- Config
    },
  },
  { "tronikelis/ts-autotag.nvim" },
  {
    "kylechui/nvim-surround",
    version = "^3.0.0", -- Use for stability; omit to use `main` branch for the latest features
    event = "VeryLazy",
    config = function()
      require("nvim-surround").setup {
        -- Configuration here, or leave empty to use defaults
        keymaps = {
          insert = "<C-g>s",
          insert_line = "<C-g>S",
          normal = "ys",
          normal_cur = "yss",
          normal_line = "yS",
          normal_cur_line = "ySS",
          visual = "S",
          visual_line = "gS",
          delete = "ds",
          change = "cs",
          change_line = "cS",
        },
      }
    end,
  },
  {
    "mfussenegger/nvim-lint",
    event = { "BufReadPre", "BufNewFile" },
    config = function()
      require "configs.lint"
    end,
  },

  -- Python
  {
    "linux-cultist/venv-selector.nvim",
    branch = "main",
    ft = "python",
    dependencies = { "neovim/nvim-lspconfig", "nvim-telescope/telescope.nvim" },
    opts = {
      -- Depuis la réécriture (branche `main`), les options ne sont plus à la
      -- racine : elles vivent sous `options` (et les recherches sous `search`).
      -- Les anciennes options `auto_refresh` / `stay_on_this_version` n'existent
      -- plus et étaient ignorées.
      options = {
        -- Mémorise le dernier venv choisi par projet.
        enable_cached_venvs = true,
        -- Le réactive automatiquement à l'ouverture d'un fichier du projet.
        cached_venv_automatic_activation = true,
        -- Applique VIRTUAL_ENV / CONDA_PREFIX dans Neovim (utilisé par mypy).
        set_environment_variables = true,
      },
    },
    keys = {
      { "<leader>pv", "<cmd>VenvSelect<cr>", desc = "Python: Select venv" },
    },
  },
  {
    "nvim-neotest/neotest",
    lazy = true,
    dependencies = {
      "nvim-neotest/nvim-nio",
      "nvim-lua/plenary.nvim",
      { "nvim-treesitter/nvim-treesitter", branch = "main" },
      "nvim-neotest/neotest-python",
      "olimorris/neotest-phpunit",
    },
    config = function()
      local adapters = {
        require "neotest-python" {
          dap = { justMyCode = false },
          runner = "pytest",
          python = ".venv/bin/python",
        },
      }

      local ok_phpunit, phpunit = pcall(require, "neotest-phpunit")
      if ok_phpunit then
        table.insert(
          adapters,
          phpunit {
            phpunit_cmd = function()
              if vim.fn.filereadable "vendor/bin/pest" == 1 then
                return "vendor/bin/pest"
              end
              if vim.fn.filereadable "vendor/bin/phpunit" == 1 then
                return "vendor/bin/phpunit"
              end
              return "phpunit"
            end,
          }
        )
      end

      require("neotest").setup {
        adapters = adapters,
      }
    end,
  },

  -- Java
  {
    "mfussenegger/nvim-jdtls",
    ft = "java",
  },
  {
    "mfussenegger/nvim-dap",
    lazy = true,
    config = function()
      local dap = require "dap"
      -- UI basique pour le debug
      vim.keymap.set("n", "<F5>", dap.continue, { desc = "Debug: Continue" })
      vim.keymap.set("n", "<F10>", dap.step_over, { desc = "Debug: Step over" })
      vim.keymap.set("n", "<F11>", dap.step_into, { desc = "Debug: Step into" })
      vim.keymap.set("n", "<F12>", dap.step_out, { desc = "Debug: Step out" })
      vim.keymap.set("n", "<leader>b", dap.toggle_breakpoint, { desc = "Debug: Toggle breakpoint" })
      vim.keymap.set("n", "<leader>B", function()
        dap.set_breakpoint(vim.fn.input "Breakpoint condition: ")
      end, { desc = "Debug: Conditional breakpoint" })
    end,
  },
  {
    "rcarriga/nvim-dap-ui",
    dependencies = { "mfussenegger/nvim-dap", "nvim-neotest/nvim-nio" },
    lazy = true,
    config = function()
      local dapui = require "dapui"
      dapui.setup()
      local dap = require "dap"
      dap.listeners.after.event_initialized["dapui_config"] = function()
        dapui.open()
      end
      dap.listeners.before.event_terminated["dapui_config"] = function()
        dapui.close()
      end
      dap.listeners.before.event_exited["dapui_config"] = function()
        dapui.close()
      end
      vim.keymap.set("n", "<leader>du", dapui.toggle, { desc = "Debug: Toggle UI" })
    end,
  },

  -- PostgreSQL / SQL
  {
    "tpope/vim-dadbod",
    cmd = "DB",
  },
  {
    "kristijanhusak/vim-dadbod-ui",
    dependencies = {
      { "tpope/vim-dadbod" },
      { "kristijanhusak/vim-dadbod-completion", ft = { "sql", "mysql", "plpgsql" } },
    },
    cmd = { "DBUI", "DBUIToggle", "DBUIAddConnection", "DBUIFindBuffer" },
    keys = {
      { "<leader>db", "<cmd>DBUIToggle<cr>", desc = "DB: Toggle UI" },
      { "<leader>da", "<cmd>DBUIAddConnection<cr>", desc = "DB: Add connection" },
      { "<leader>df", "<cmd>DBUIFindBuffer<cr>", desc = "DB: Find buffer" },
    },
    init = function()
      vim.g.db_ui_use_nerd_font_icons = 1
      vim.g.db_ui_save_location = vim.fn.expand "~/.local/share/nvim/db_ui"
      vim.g.db_ui_execute_on_save = false
    end,
  },
}
