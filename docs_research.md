# Recherche docs Neovim + modules — corrections appliquées

Date : 2026-12-27 · Config : NvChad **v2.5**, lazy.nvim, Neovim **0.12.5** (LuaJIT)
État : tout est appliqué dans le sandbox, sur la branche `arena/47c0671c-config-nvim`.

---

## 1. Verdict du freeze (audit)

Ce n'est **pas** une config Lua invalide : c'est **trop de processus LSP en même temps**
sur un petit projet PHP, plus la restauration automatique des sessions.

| Processus | CPU (audit) | Origine |
|---|---|---|
| `intelephense` (node) | 131–136 % | 2ᵉ LSP PHP, activé en plus de phpactor |
| `tailwindcss-language-server` (node) | 24–29 % | `filetypes` du LSP Tailwind contenait `"php"` |
| `phpactor` (php) | 10–12 % | LSP PHP principal |

+ **49 sessions** auto-restaurées au démarrage (`auto_restore` + `auto_restore_last_session`
+ `cwd_change_handling`).

→ Corrigé. Les 3 causes sont supprimées.

---

## 2. Corrections appliquées (12)

### 🔥 Le freeze
| # | Fichier | Correction |
|---|---|---|
| 1 | `lua/configs/lspconfig.lua` | **Un seul LSP PHP** : `intelephense` commenté (bloc conservé, réactivable en 1 ligne), `phpactor` conservé. |
| 2 | `lua/configs/lspconfig.lua` | **Tailwind LSP** : `"php"` et `"blade"` retirés des `filetypes` → plus de démarrage sur du PHP. |
| 3 | `lua/plugins/init.lua` | **auto-session** : `auto_restore = false`, `auto_restore_last_session = false`, `cwd_change_handling = false` (la sauvegarde auto reste activée). |

### ⚠️ Bugs de configuration
| # | Fichier | Correction |
|---|---|---|
| 4 | `lua/configs/lspconfig.lua` | **Formatage en double** : le `BufWritePre` manuel qui rappelait `conform.format` est supprimé (conform pose déjà le sien). |
| 5 | `lua/configs/conform.lua` | `lsp_fallback = true` → **`lsp_format = "fallback"`**. `lsp_fallback` n'existe pas dans conform : l'option était ignorée silencieusement, le fallback LSP ne marchait donc jamais. |
| 6 | `lua/configs/conform.lua` | **Deux formateurs PHP** (`pint` + `php_cs_fixer`) se marchaient dessus → `php_cs_fixer` a maintenant une `condition` : il ne s'exécute que si `pint` est indisponible. |
| 7 | `lua/configs/lint.lua` | `goto continue` / `::continue::` **retiré** → réécriture en `if/else` (portable, plus d'erreur `luac` de l'audit). |
| 8 | `lua/configs/lint.lua` | `linters_by_ft.python` est maintenant filtré sur les exécutables présents (comme PHP), sinon `try_lint` planterait sur un `mypy` absent. |

### 🔧 Dettes /modernisation
| # | Fichier | Correction |
|---|---|---|
| 9 | `lua/plugins/init.lua` | **nvim-treesitter `master` → `main`**. La branche `master` est gelée et son README indique explicitement *« Neovim 0.12 is not supported »* (elle exige 0.10/0.11). `main` exige 0.12+ ✅. Réécriture complète : `nvim-treesitter.configs`/`ensure_installed` → `require("nvim-treesitter").install()` + autocmd `FileType` (`vim.treesitter.start()` + `indentexpr` si `indents.scm` existe) + auto-installation à la première ouverture d'un langage. |
| 10 | `lua/plugins/init.lua` | **nvim-treesitter-textobjects ajouté** (branche `main`) : le module `textobjects` a été retiré de nvim-treesitter sur `main`. Au passage, les captures `@tag.outer`/`@tag.inner` de l'ancienne config **n'existent dans aucune requête amont** (ni `master` ni `main`) → les touches `a t`/`i t` ne faisaient rien. Elles sont rebindées sur des captures réelles : `af/if`, `ac/ic`, `ap/ip`, `ab/ib`, `al/il`, `am/im` (+ `a t`/`i t` conservés sur `@class`). |
| 11 | `lua/plugins/init.lua` + `lua/configs/lint.lua` | **none-ls.nvim retiré** (archivé, successor de null-ls archivé en 2023). Il ne servait qu'au `mypy` Python → migré vers le linter **natif nvim-lint** (`linters_by_ft.python = { "mypy" }`) qui respecte `VIRTUAL_ENV`/`CONDA_PREFIX`. `lua/configs/none-ls.lua` supprimé. |
| 12 | `lua/plugins/init.lua` | **venv-selector** : `branch = "main"` explicite **et options corrigées**. La réécriture `main` a changé le schéma (`opts = { options = {...}, search = {...} }`) ; les anciennes options `auto_refresh` / `stay_on_this_version` **n'existent plus** et étaient déjà ignorées sur la version installée. |
| 13 | `lua/plugins/init.lua` | **telescope** : pin `commit = "7dbbcfdd…"` (compat 0.10.x) retiré → dernière version `master` (le pin était inutile en 0.12). |
| 14 | `lua/plugins/nvim_updater.lua` | `branch = "release-0.10"` → **`"release-0.12"`** (un `:NVUpdate…` reconstruisait la 0.10 au lieu de la 0.12). |
| 15 | `lazy-lock.json` | Synchronisé : `none-ls.nvim` supprimé, `nvim-treesitter` → `main` + `nvim-treesitter-textobjects` ajoutés, `telescope.nvim` → dernier commit, `venv-selector` → `main`. |

---

## 3. Ce qui a été vérifié et laissé tel quel (API correctes)

| Module | Verdict |
|---|---|
| `nvchad.configs.lspconfig.defaults()` | ✅ La branche v2.5 utilise déjà `vim.lsp.config("*")` + `vim.lsp.enable` et un autocmd `LspAttach` → les keymaps LSP de NvChad (`gD`, `K`, `gi`, `<leader>sh`, `<leader>ra`, `<leader>ca`, `gr`) s'appliquent bien à **tous** tes serveurs. |
| `workspace_required = false` (emmet) | ✅ Toujours valide et documenté en 0.12.5 (le champ `single_file_support` n'existe pas dans 0.12). |
| `nvim-cmp` + `cmp_nvim_lsp.default_capabilities()` | ✅ |
| `nvim-dap`, `nvim-dap-ui`, `neotest` (+ python/phpunit) | ✅ |
| `nvim-jdtls` (`start_or_attach`, `find_root`) | ✅ |
| `nvim-emmet` (`wrap_with_abbreviation`) | ✅ |
| `ts-autotag.rename()` (fork tronikelis) | ✅ API confirmée par le README du fork. |
| `referencer.setup()` | ✅ |
| `nvim-ufo` (`opts = {}` + `foldlevel=99` dans `options.lua`) | ✅ |
| `mason.nvim` (boucle `mason-registry`) | ✅ — le cœur de mason n'a plus `ensure_installed`, ta boucle est la méthode documentée. |
| `nvim-lspconfig` | Le framework `require('lspconfig')` est déprécié mais **tu ne l'utilises plus** : tout passe par `vim.lsp.config` / `vim.lsp.enable`. |

---

## 4. ⚠️ Prérequis et étapes manuelles (sur ta machine)

### 4.1 tree-sitter CLI — obligatoire pour la branche `main`
La branche `main` **compile** les parseurs avec la CLI `tree-sitter` (**≥ 0.26.1**, à installer
via le gestionnaire de paquets du système, **pas via npm**) :

```bash
# Debian/Ubuntu
sudo apt install tree-sitter-cli        # ou cargo install tree-sitter-cli
# Arch
sudo pacman -S tree-sitter-cli
# macOS
brew install tree-sitter-cli
```
Sans elle, `require("nvim-treesitter").install(...)` échoue et aucun parseur n'est construit.

### 4.2 Supprimer les anciens parseurs (ils masqueraient les nouveaux)
La branche `master` compilait les parseurs **dans le dossier du plugin** ; `main` les installe
dans `stdpath("data")/site`. Les anciens doivent partir :

```bash
rm -f ~/.local/share/nvim/lazy/nvim-treesitter/parser/*.so
```

### 4.3 Nettoyer les vieux processus LSP encore vivants
```bash
pkill -f intelephense
pkill -f phpactor
pkill -f tailwindcss-language-server
```

### 4.4 Installer / mettre à jour les plugins
```bash
cd ~/.config/nvim && git pull
nvim   # :Lazy sync   (ou :Lazy install nvim-treesitter nvim-treesitter-textobjects)
```
Puis, dans Neovim : `:TSUpdate` pour reconstruire les parseurs.

### 4.5 Vérifications
```bash
pgrep -af 'intelephense|phpactor|tailwindcss-language-server'   # doit être vide
:checkhealth vim.lsp
:checkhealth lazy
:checkhealth ts-autotag
:TSInstallInfo      # les parseurs sont bien "installed"
```

---

## 5. Rollback

Si la migration treesitter pose problème, dans `lua/plugins/init.lua` :
remplacer `branch = "main"` par `branch = "master"` et revenir à
`require("nvim-treesitter.configs").setup { ensure_installed = {...} }`
(la branche `master` reste épinglée dans le dépôt, même si elle n'est plus supportée par 0.12).

---

## 6. Récapitulatif des fichiers modifiés

```
lua/configs/lspconfig.lua   | 59 +++----  (1 LSP PHP, Tailwind, formatage en double)
lua/configs/conform.lua     | 15 ++-     (lsp_format, un seul formateur PHP)
lua/configs/lint.lua        | 26 ++-     (goto, mypy, filtre des exécutables)
lua/configs/none-ls.lua     | 27 ----    (supprimé)
lua/plugins/init.lua        | 182 +++--  (treesitter main, textobjects, auto-session, none-ls, telescope, venv-selector, mason)
lua/plugins/nvim_updater.lua|  2 +-     (release-0.12)
lazy-lock.json              |  7 +-      (synchronisé)
docs_research.md            |  nouveau   (ce document)
```

Les 18 fichiers Lua de la config passent le parseur Lua (validation syntaxique complète).
