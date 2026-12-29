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

## 2. Corrections appliquées (15)

### Le freeze
| # | Fichier | Correction |
|---|---|---|
| 1 | `lua/configs/lspconfig.lua` | **Un seul LSP PHP** : `intelephense` commenté (bloc conservé, réactivable en 1 ligne), `phpactor` conservé. |
| 2 | `lua/configs/lspconfig.lua` | **Tailwind LSP** : `"php"` et `"blade"` retirés des `filetypes` → plus de démarrage sur du PHP. |
| 3 | `lua/plugins/init.lua` | **auto-session** : `auto_restore = false`, `auto_restore_last_session = false`, `cwd_change_handling = false` (la sauvegarde auto reste activée). |

### Bugs de configuration
| # | Fichier | Correction |
|---|---|---|
| 4 | `lua/configs/lspconfig.lua` | **Formatage en double** : le `BufWritePre` manuel qui rappelait `conform.format` est supprimé (conform pose déjà le sien). |
| 5 | `lua/configs/conform.lua` | `lsp_fallback = true` → **`lsp_format = "fallback"`**. `lsp_fallback` n'existe pas dans conform : l'option était ignorée silencieusement, le fallback LSP ne marchait donc jamais. |
| 6 | `lua/configs/conform.lua` | **Deux formateurs PHP** (`pint` + `php_cs_fixer`) se marchaient dessus → `php_cs_fixer` a maintenant une `condition` : il ne s'exécute que si `pint` est indisponible. |
| 7 | `lua/configs/lint.lua` | `goto continue` / `::continue::` **retiré** → réécriture en `if/else` (portable, plus d'erreur `luac` de l'audit). |
| 8 | `lua/configs/lint.lua` | `linters_by_ft.python` est maintenant filtré sur les exécutables présents (comme PHP), sinon `try_lint` planterait sur un `mypy` absent. |

### Dettes / modernisation
| # | Fichier | Correction |
|---|---|---|
| 9 | `lua/plugins/init.lua` | **nvim-treesitter `master` → `main`**. La branche `master` est gelée et son README indique explicitement *« Neovim 0.12 is not supported »* (elle exige 0.10/0.11). `main` exige 0.12+ ✅. Réécriture complète : `nvim-treesitter.configs`/`ensure_installed` → `require("nvim-treesitter").install()` + autocmd `FileType` (`vim.treesitter.start()` + `indentexpr` si `indents.scm` existe) + auto-installation à la première ouverture d'un langage. |
| 10 | `lua/plugins/init.lua` | **nvim-treesitter-textobjects ajouté** (branche `main`) : le module `textobjects` a été retiré de nvim-treesitter sur `main`. Au passage, les captures `@tag.outer`/`@tag.inner` de l'ancienne config **n'existent dans aucune requête amont** (ni `master` ni `main`) → les touches `a t`/`i t` ne faisaient rien. Elles sont rebindées sur des captures réelles : `af/if`, `ac/ic`, `ap/ip`, `ab/ib`, `al/il`, `am/im` (+ `a t`/`i t` conservés sur `@class`). |
| 11 | `lua/plugins/init.lua` + `lua/configs/lint.lua` | **none-ls.nvim retiré** (archivé, successor de null-ls archivé en 2023). Il ne servait qu'au `mypy` Python → migré vers le linter **natif nvim-lint** (`linters_by_ft.python = { "mypy" }`). `lua/configs/none-ls.lua` supprimé. |
| 12 | `lua/plugins/init.lua` | **venv-selector** : `branch = "main"` explicite **et options corrigées**. La réécriture `main` a changé le schéma (`opts = { options = {...}, search = {...} }`) ; les anciennes options `auto_refresh` / `stay_on_this_version` **n'existent plus** et étaient déjà ignorées sur la version installée. |
| 13 | `lua/plugins/init.lua` | **telescope** : pin `commit = "7dbbcfdd…"` (compat 0.10.x) retiré → dernière version `master` (le pin était inutile en 0.12). |
| 14 | `lua/plugins/nvim_updater.lua` | `branch = "release-0.10"` → **`"release-0.12"`** (un `:NVUpdate…` reconstruisait la 0.10 au lieu de la 0.12). |
| 15 | `lazy-lock.json` | Synchronisé : `none-ls.nvim` supprimé, `nvim-treesitter` → `main` + `nvim-treesitter-textobjects` ajoutés, `telescope.nvim` → dernier commit, `venv-selector` → `main`. |

---

## 3. Setup complet Java

### Fichiers
- **`lua/configs/java.lua`** (nouveau) — toute la configuration eclipse.jdt.ls :
  - **Détection des JDK** : `JAVA_HOME`, `java` du `PATH` (via `uv.fs_realpath` pour
    traverser les symlinks `/usr/bin/java` → `/etc/alternatives` → `/usr/lib/jvm/...`),
    et `/usr/lib/jvm/*`. Le nommage respecte l'`enum ExecutionEnvironment` d'eclipse.jdt.ls
    (`JavaSE-1.8`, `JavaSE-17`, `JavaSE-21`…).
  - **JDK de lancement** : eclipse.jdt.ls exige **Java 21+** → on cherche le JDK ≥ 21
    pour le lancer, sinon `java` du `PATH`.
  - **Chemins Mason** : `jdtls` (launcher `org.eclipse.equinox.launcher_*.jar` + répertoire
    de config détecté par OS : `config_linux` / `config_mac` / `config_win`),
    `java-debug-adapter`, `java-test`.
  - **Bundles DAP** : `com.microsoft.java.debug.plugin-*.jar` + les jars de
    `vscode-java-test` (en excluant `runner-jar-with-dependencies.jar` et `jacocoagent.jar`).
  - **Données par projet** : `~/.cache/jdtls/workspace/<projet>` (sinon l'index est
    recréé à chaque reboot).
  - **Runtimes** déclarés dans `settings.java.configuration.runtimes` → sans ça,
    eclipse.jdt.ls affiche « Java XY language features are not available ».
  - `M.available()` : message clair si jdtls ou un JDK manque (au lieu d'une erreur
    `vim.lsp.start` avec un `nil` dans `cmd`).
- **`ftplugin/java.lua`** (réécrit) — branche les raccourcis sur ce module.

### Ce qui a été corrigé
| Avant | Après |
|---|---|
| JDK codés en dur (`/usr/lib/jvm/java-21-openjdk-amd64`) | détection automatique multi-JDK |
| `jdtls.setup_dap{...}` + `setup_dap_main_class_configs()` **à chaque attachement** | `start_or_attach(config, { dap = { hotcodereplace = "auto" } })` : l'adaptateur DAP est enregistré une fois, et la **découverte automatique des classes `main`** est réactivée (l'appel manuel à `setup_dap_main_class_configs()` désactivait justement le provider `dap.providers.configs.jdtls`) |
| `maven.setup_commands()` à chaque attachement | appelé une seule fois |
| pas de génération de tests | `<leader>jg` → `jdtls.tests.generate()`, `<leader>js` → `jdtls.tests.goto_subjects()` |

### Raccourcis Java
| Touche | Action |
|---|---|
| `<leader>jo` | organize imports |
| `<leader>jv` | extract variable (normal + visuel) |
| `<leader>jc` | extract constant |
| `<leader>jm` | extract method |
| `<leader>jt` / `<leader>jT` | test méthode / test classe (lance le débogueur JUnit) |
| `<leader>jg` | **générer un test** |
| `<leader>js` | aller au sujet du test |
| `<leader>jd` | debugger |
| `<leader>mu` | `:JdtUpdateConfig` (rafraîchit la config Maven) |
| `<leader>mr` `<leader>mt` `<leader>mp` `<leader>mv` `<leader>md` | Maven run / test / package / verify / dependency:tree |

Commandes Maven existantes conservées (`:MavenCompile`, `:MavenTest`, `:MavenPackage`,
`:MavenGoal`, …) + `:JdtCompile`, `:JdtSetRuntime`, `:JdtUpdateDebugConfig`,
`:JdtUpdateHotcode`, `:JdtBytecode`, `:JdtJshell` fournies par nvim-jdtls.

---

## 4. Setup complet C

### Les 6 piliers

| Pilier | Outil | Mise en œuvre |
|---|---|---|
| **LSP** | `clangd` (Mason) | `lua/configs/lspconfig.lua` via `vim.lsp.config`/`vim.lsp.enable` |
| **Debug** | `codelldb` (Mason) | `ftplugin/c.lua`, adaptateur DAP `type = "executable"` (stdio) |
| **Format** | `clang-format` | `lua/configs/conform.lua` |
| **Lint** | `clang-tidy` | `lua/configs/lint.lua` (linter natif `clangtidy`) |
| **Build** | CMake / Make | `ftplugin/c.lua` (`:CConfigure`, `:CBuild`, `:CClean`, `:CRun`, `:CTest`) |
| **Syntaxe** | treesitter `c` | parseur `c` ajouté à la liste d'installation |

Un LSP **CMake** (`neocmake`) a aussi été ajouté pour l'édition des `CMakeLists.txt`.

### Points importants vérifiés dans la doc
- **clangd a besoin de savoir comment le fichier est compilé.** Il cherche
  `compile_commands.json` (puis `compile_flags.txt`), en remontant du fichier vers la
  racine. `:CConfigure` génère donc la base avec `-DCMAKE_EXPORT_COMPILE_COMMANDS=1`.
  Sans ça, clangd produit des erreurs « header not found » omniprésentes.
- `root_markers` alignés sur ceux de nvim-lspconfig : `.clangd`, `.clang-tidy`,
  `.clang-format`, `compile_commands.json`, `compile_flags.txt`, `configure.ac`, `.git`.
- `init_options = { fallbackFlags = { "-std=c11" } }` : utilisé seulement si aucune base
  de compilation n'est trouvée.
- `-j=2` + `--background-index-priority=low` : l'indexation en arrière-plan ne sature
  plus le CPU (c'était la cause du freeze avec les LSP PHP).
- `--query-driver=...` : clangd interroge le vrai compilateur pour trouver la
  bibliothèque standard.
- **codelldb ≥ 1.11 supporte stdio** (Mason fournit la 1.12.3) → `type = "executable"`
  au lieu du serveur TCP avec `${port}`.
- **conform** : le formateur s'appelle `clang-format` (avec un tiret). `clang_format`
  n'est qu'un alias déprécié.
- **nvim-lint** : le linter s'appelle `clangtidy` et **n'a pas de champ `extra_args`**
  (c'est un concept null-ls). Les arguments dynamiques passent par `wrap_linter`, qui
  est appelé avant l'évaluation de `cmd`/`args`. C'est aussi utilisé pour passer
  `--python-executable` à mypy selon le venv actif.

### Raccourcis C (buffer-local)
| Touche | Action |
|---|---|
| `<leader>cr` | compile et exécute le fichier courant |
| `<leader>cb` | build (CMake ou make) |
| `<leader>ct` | tests (ctest ou `make test`) |
| `<leader>cx` | clean |
| `<leader>cl` | clang-tidy sur le fichier courant |
| `<leader>ck` | configure CMake (génère `compile_commands.json`) |
| `<leader>cd` | debugger (codelldb) |
| `<leader>cp` | toggle breakpoint |

### Commandes
`:CConfigure` `:CBuild` `:CClean` `:CTest` `:CRun` `:CRunBuilt` `:CLint`

---

## 5. Ce qui a été vérifié et laissé tel quel (API correctes)

| Module | Verdict |
|---|---|
| `nvchad.configs.lspconfig.defaults()` | ✅ La branche v2.5 utilise déjà `vim.lsp.config("*")` + `vim.lsp.enable` et un autocmd `LspAttach` → les keymaps LSP de NvChad (`gD`, `K`, `gi`, `<leader>sh`, `<leader>ra`, `<leader>ca`, `gr`) s'appliquent bien à **tous** tes serveurs. |
| `workspace_required = false` (emmet) | ✅ Toujours valide et documenté en 0.12.5. |
| `nvim-cmp` + `cmp_nvim_lsp.default_capabilities()` | ✅ |
| `nvim-dap`, `nvim-dap-ui`, `neotest` (+ python/phpunit) | ✅ |
| `nvim-jdtls` (`start_or_attach`, `find_root`, `setup_dap`, `tests.generate`) | ✅ — `start_or_attach` force `config.name = "jdtls"` lui-même. |
| `nvim-emmet` (`wrap_with_abbreviation`) | ✅ |
| `ts-autotag.rename()` (fork tronikelis) | ✅ |
| `referencer.setup()` | ✅ |
| `nvim-ufo` (`opts = {}` + `foldlevel=99`) | ✅ |
| `mason.nvim` (boucle `mason-registry`) | ✅ — le cœur de mason n'a plus `ensure_installed`, ta boucle est la méthode documentée. |
| `nvim-lspconfig` | Le framework `require('lspconfig')` est déprécié mais **tu ne l'utilises plus** : tout passe par `vim.lsp.config` / `vim.lsp.enable`. |

> Note : le dépôt GitHub `mfussenegger/nvim-jdtls` est un **miroir** de
> `codeberg.org/mfussenegger/nvim-jdtls`. Le miroir est à jour (dernier commit
> `6e9d953f`, 2026-05-20) mais peut être en retard sur le codeberg. Le miroir GitHub reste
> utilisé (plus fiable pour `lazy` que Codeberg).

---

## 6. Prérequis et étapes manuelles (sur ta machine)

### 6.1 tree-sitter CLI — obligatoire pour la branche `main`
La branche `main` **compile** les parseurs avec la CLI `tree-sitter` (**≥ 0.26.1**,
à installer via le gestionnaire de paquets du système, **pas via npm**) :

```bash
sudo apt install tree-sitter-cli   # ou cargo install tree-sitter-cli
brew install tree-sitter-cli       # macOS
```

### 6.2 Supprimer les anciens parseurs (ils masqueraient les nouveaux)
```bash
rm -f ~/.local/share/nvim/lazy/nvim-treesitter/parser/*.so
```

### 6.3 Nettoyer les vieux processus LSP encore vivants
```bash
pkill -f intelephense
pkill -f phpactor
pkill -f tailwindcss-language-server
```

### 6.4 Installer / mettre à jour les plugins
```bash
cd ~/.config/nvim && git pull
nvim   # :Lazy sync
```
Puis `:TSUpdate` pour reconstruire les parseurs.

Si Neovim affiche `attempt to call field 'install' (a nil value)`, le checkout
`nvim-treesitter` est encore sur `master` (cette branche expose `setup` mais pas
`install`). Après avoir récupéré le correctif du spec, exécutez **`:Lazy sync`**
pour changer de branche, puis `:TSUpdate`. Le repli temporaire dans la config
évite le plantage pendant cette migration, mais `main` reste la cible pour
Neovim 0.12.

### 6.5 Outillage C
Les paquets Mason `clangd`, `clang-format`, `clang-tidy`, `codelldb`, `cmake` et
`neocmakelsp` sont ajoutés à la liste d'installation automatique. Ils s'installent au
prochain démarrage (`:MasonInstall clangd clang-format clang-tidy codelldb cmake neocmakelsp`).

Pour que clangd connaisse les flags du projet, génère la base de compilation :
```bash
cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=1
```
ou, dans un projet CMake existant, un lien symbolique vers `build/compile_commands.json`.

### 6.6 Vérifications
```bash
pgrep -af 'intelephense|phpactor|tailwindcss-language-server'   # doit être vide
:checkhealth vim.lsp
:checkhealth lazy
:checkhealth ts-autotag
:TSInstallInfo      # les parseurs sont bien "installed"
```

---

## 7. Rollback

Si la migration treesitter pose problème, dans `lua/plugins/init.lua` :
remplacer `branch = "main"` par `branch = "master"` et revenir à
`require("nvim-treesitter.configs").setup { ensure_installed = {...} }`
(la branche `master` reste épinglée dans le dépôt, même si elle n'est plus supportée par 0.12).

---

## 8. Fichiers modifiés

```
lua/configs/java.lua       |  nouveau   (config eclipse.jdt.ls, détection JDK, bundles DAP)
ftplugin/java.lua          |  réécrit   (raccourcis sur configs/java.lua)
ftplugin/c.lua             |  nouveau   (DAP codelldb, build CMake/Make, tests, lint)
lua/configs/lspconfig.lua  |  + clangd, + neocmake
lua/configs/conform.lua    |  + clang-format pour c/cpp/objc/objcpp
lua/configs/lint.lua       |  + clangtidy, wrap_linter (args dynamiques)
lua/plugins/init.lua       |  + paquets Mason C, + parseur treesitter "c"
lua/mappings.lua           |  + <F5> gère le C
test/stubs/run.lua         |  nouveau   (banc de test, stub de l'API vim)
docs_research.md           |  ce document
```

**Validation** : les 20 fichiers Lua de la config passent le parseur Lua (Lua 5.5 via
`lupa`, plus `luaparser`), et 14 tests fonctionnels passent (détection des JDK, génération
de la config jdtls, dispatch CMake/Make/ctest, enregistrement des commandes).
