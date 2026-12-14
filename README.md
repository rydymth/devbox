# devbox: terminal Emacs for Swift and Go, locally or in GitHub Codespaces

One container image with **Emacs in your terminal**, **Vim keys**, a **LazyVim-style SPC leader**,
LSP, debugging and GitHub Copilot, for Swift and Go projects. Run it two ways:
- in **GitHub Codespaces**, for any repo that has a `.devcontainer/devcontainer.json` pointing at this image;
- **locally** with podman on Windows (`devbox.ps1`).

**What's inside (Ubuntu 24.04):**
- Swift 6.4 and Go (latest)
- Emacs 29 (terminal build) with:
  - evil (Vim) and which-key
  - eglot (LSP) and dape (debugger)
  - vertico + consult (fuzzy finding)
  - magit (git) and eat (terminal)
  - copilot.el (inline suggestions)
- Language servers: `sourcekit-lsp` (Swift), `gopls` (Go)
- Debuggers: `lldb-dap` (Swift), `dlv` (Go)
- GitHub Copilot CLI (`copilot`)
- `ripgrep`, `fd`, `tmux`, `lazygit`, `jq`, `zstd`

## The files

| File | What it is |
|---|---|
| `Containerfile` | The image |
| `.github/workflows/image.yml` | Builds the image and publishes it as `ghcr.io/rydymth/devbox:latest` when the files that go into it change, monthly, or by hand |
| `emacs/` | The Emacs config (`init.el`, `early-init.el`) |
| `emacs-home/` | Two stubs, copied to `~/.emacs.d`, that load `emacs/` |
| `post-create.sh` | One-time setup in a new container: Emacs stubs, git, SSH keys (local only) |
| `install.sh` | Codespaces dotfiles hook: keeps a codespace on your latest pushed Emacs config |
| `template/devcontainer.json` | Copy into a project to open it in a codespace with this image |
| `.devcontainer/` | A codespace for working on this repo itself |
| `devbox.ps1` | Running it locally with podman |
| `bashrc-devbox.sh`, `tmux.conf` | Shell and tmux settings |

---

## First-time setup (once)

1. **Push this repo to GitHub as `devbox`.** The workflow starts and publishes the image (Actions tab; ~20 min the first time, faster later from the cache). A codespace can't start until it's finished (green).
2. **Package visibility.** On GitHub: your profile → Packages → `devbox` → Package settings → Change visibility.
   - **Public** is simplest: nothing in the image is secret, and every codespace can pull it.
   - If you keep it **private**, add each repo that uses it under **Manage Codespaces access**.
3. **Dotfiles (recommended).** github.com/settings/codespaces → **Dotfiles** → tick *Automatically install dotfiles* → choose the `devbox` repo.
   - Every new codespace then runs `install.sh`, which points Emacs at the latest `emacs/` from this repo.
   - Without it, codespaces use the config baked into the image, which is only as new as the last image build.
   - In codespaces that don't use this image, `install.sh` does nothing.
4. **Idle timeout:** on the same settings page, set it to 30 minutes, so a forgotten codespace stops by itself.

## Using it in Codespaces

**Add it to a project, once per repo:** copy `template/devcontainer.json` to `<repo>/.devcontainer/devcontainer.json`, then commit and push.
- For a Go project, delete the `hostRequirements` line; 2 cores are plenty.

### From a browser (Windows)

1. **Create a codespace:** on the repo's page, **Code → Codespaces → +**.
   - It picks the 4-core machine for Swift, from `hostRequirements`.
   - The first start pulls the image, which takes a few minutes. Later starts are quick.
2. **Install it as an app:** in Edge or Chrome, use the ⋯ menu → *Apps* → *Install*, or the install icon in the address bar.
   - In a normal browser tab, the browser keeps `Ctrl+W`, `Ctrl+N` and `Ctrl+T` for itself, so Emacs never sees them. In the app window, they reach Emacs.
3. **Open the terminal:** ``Ctrl+` ``. Maximise it: right-click the panel title → *Maximize Panel Size*.
4. Run `e .`. You start in `/workspaces/<repo>`.

The `devcontainer.json` already tells the terminal to pass every key to Emacs (`sendKeybindingsToShell`) and to keep Emacs' colours as they are.

**Coming back:** github.com/codespaces lists your codespaces. Open the one you were using (it starts again if it was stopped), then the terminal, then `e`. The Emacs server and your buffers are still there if the codespace didn't stop.

### From a terminal: `gh` (e.g. Termux on Android)

`gh codespace ssh` gives you a plain SSH terminal: every key reaches Emacs, and nothing of VS Code is in the way.

**It needs an SSH server inside the codespace.** The project's `devcontainer.json` must have this block (add it after `"init": true,`), and the codespace must be created after it was added:

```jsonc
  "features": { "ghcr.io/devcontainers/features/sshd:1": {} },
```

**Setup, once, in Termux:**

```sh
pkg install gh openssh
gh auth login
gh auth refresh -h github.com -s codespace
```

**Every day:**

```sh
gh codespace ssh          # pick the codespace; it starts it if it's stopped
tmux new -A -s main       # a dropped connection then loses nothing: run this again to come back
e .
```

- Create codespaces from here too, with `gh codespace create -R rydymth/<repo>`, or in the browser.
- **Termux keys:** `Esc`, `Ctrl` and `Alt` are on Termux's extra-keys row above the keyboard. Emacs' `M-` keys are `Alt`, or `Esc` and then the key.

### Good to know

- **Copilot:** sign in once per codespace with `SPC a l`, and `/login` in the CLI (`SPC a c`).
  - The sign-in survives stopping and starting the codespace.
  - It doesn't survive a codespace rebuild or a new codespace.
- **Git** works out of the box: Codespaces sets your identity and GitHub access.
- **Ports:** a server you start in the codespace shows up in VS Code's *Ports* tab, and can be opened from there. From a terminal: `gh codespace ports forward <remote>:<local>`.
- **Costs:** Codespaces bills by core-hour. A personal account includes 120 core-hours a month: 30 hours on 4 cores.
  - Stop codespaces you aren't using: github.com/codespaces → ⋯ → *Stop codespace*, or `gh codespace stop`.
  - Delete finished ones the same way (*Delete*, or `gh codespace delete`). Pushed work is safe; anything uncommitted is lost.
- **Changing the config:** edit `emacs/init.el` in a codespace of this repo (it links Emacs to that checkout) or locally. Push it. New codespaces pick it up through dotfiles.
  - In an existing codespace: `cd /workspaces/.codespaces/.persistedshare/dotfiles && git pull`, then `ekill`.
- **Changing the image** (`Containerfile`): push, and the workflow publishes a new `latest`.
  - Existing codespaces keep the image they started with.
  - To move one to the new image, rebuild it: in VS Code, open the command palette (`Ctrl+Shift+P`) and run *Codespaces: Rebuild Container*, or use `gh codespace rebuild`. Or create a new codespace.

## Using it locally (podman on Windows)

From the `devbox` folder in PowerShell:

```powershell
.\devbox.ps1 pull                     # use the image the workflow published (or skip this: up builds it, ~15 min)
.\devbox.ps1 up                       # create and start the container
.\devbox.ps1 emacs deployer-swift     # Emacs at a project, right here in the terminal
.\devbox.ps1 shell                    # bash; then `e .`, `tmux`, `swift ...`, `go ...`
```

- **The folder holding `devbox` is mounted at `/workspaces`.** So a project next to it is at `/workspaces/<name>`, the same path a codespace uses.
- The other commands are `stop`, `status`, `build`, `rebuild` and `reset`:
  - **`rebuild`** keeps the volumes: Go and SwiftPM caches, Emacs history and Copilot sign-ins.
  - **`reset`** deletes the volumes too.
- **Swift `.build` folders** live in volumes, because they're slow and fragile on the Windows mount. Add a project's name to `$SwiftProjects` in `devbox.ps1`, then run `rebuild`.
- Your Windows `~/.gitconfig` and `~/.ssh` keys are brought in by `post-create.sh`.
- **Local only:** `devbox.ps1` mounts `emacs/` over the image's copy, so config edits apply after `ekill` and reopening.

**In both places, Emacs runs as a server inside the container:**
- The first `e` starts it. After that, Emacs opens in about a second, with your buffers still open.
- `SPC q q` closes your window but leaves the server running.
- `SPC q Q` (or `ekill` in the shell) stops the server.

---

## Do my Vim keys work? Yes

**Evil is a full Vim implementation, not a set of shortcuts.** All of these work as they do in Neovim:

| Works the same | Examples |
|---|---|
| Modes | Normal, insert, visual, visual-line, visual-block (`C-v`, then `I`/`A`), replace |
| Motions | `w b e ge`, `f t F T ; ,`, `0 ^ $`, `gg G`, `%`, `{ }`, `H M L`*, `C-d C-u`, `zz zt zb` |
| Operators + text objects | `d c y > < = gU gu`, with `iw aw i" a( it at ip` and the rest |
| Repeat, counts, macros, registers | `.`, `3dd`, `qa…q @a @@`, `"ay "+p` |
| Marks and jumps | `ma 'a \`a`, `C-o C-i`, `` `. `` |
| Search and replace | `/ ? n N * #`, `:%s/old/new/gc`, `:g/pat/d`, `:norm` |
| Ex commands | `:w :q :wq :e file :bd :sp :vs :noh :{range}` |
| Undo / redo | `u`, `C-r` |
| Folding | `za zc zo zR zM` |
| Windows | `C-w h/j/k/l/v/s/c/o` |
| Comments | `gc{motion}`, `gcc` |
| Surround | `ys`/`cs`/`ds`/visual `S`, **and** LazyVim's `gsa`/`gsd`/`gsr` |

\* `H` and `L` switch buffers, as in LazyVim, not move the cursor to the top/bottom of the screen.

**Your nvim settings carry over:**
- `relativenumber` → relative line numbers.
- `scrolloff=6` → `scroll-margin 6`.
- `clipboard=unnamedplus` → yanks reach your Windows clipboard (OSC 52), also through tmux and over `gh codespace ssh`.
- `autoformat=false` → nothing formats on save. Format by hand with `SPC c f`.

**What does *not* carry over:**
- Your Lua config and Neovim plugins. Their Emacs equivalents are set up here (table below).
- Plugin commands such as `:Lazy`, `:Telescope` and `:Neotree`. Use the SPC keys instead.
- `:terminal`. Use `SPC f t`.
- `C-z` suspends Emacs, as in Vim. Evil's own Emacs-mode toggle moved to `C-M-z`.
- **The terminal can't send some keys,** for example `C-.`, `C-;` and `C-SPC`, so nothing here relies on them. **F11 is Windows Terminal's full-screen key**, which is why debugging lives on `SPC d`, not on F-keys.

---

## Keys (LazyVim → here)

Press **SPC** and wait: which-key shows every key below, grouped.

### Find and move
| Key | Does | LazyVim equivalent |
|---|---|---|
| `SPC SPC` / `SPC f f` | find file in project | same |
| `SPC ,` / `SPC f b` | switch buffer (with preview) | same |
| `SPC /` / `SPC s g` | grep the project (ripgrep) | same |
| `SPC s w` | grep word under cursor | same |
| `SPC f r` | recent files | same |
| `SPC f p` | switch project | same |
| `SPC s b` | search lines in buffer | same |
| `SPC s s` / `SPC s S` | symbols in file / whole project | same |
| `SPC e` / `SPC E` | file explorer (dired) here / at project root | neo-tree |
| `s` | jump anywhere: type 1–2 characters, then a label | flash |
| `C-h/j/k/l` | move between windows | same |
| `SPC -` / `SPC \|` | split below / right | same |
| `SPC w …` | window keys (`d` close, `m` maximise, `v`, `s`, `o`, …) | same |

Inside any fuzzy list: type words in any order, move with `C-j`/`C-k`, pick with `RET`, leave with `Esc`.

### Buffers
| Key | Does |
|---|---|
| `H` / `L`, `[b` / `]b` | previous / next buffer |
| `SPC b b` or `` SPC ` `` | the buffer you were just in |
| `SPC b d` | close buffer |
| `SPC b o` | close all other buffers |
| `SPC b i` | buffer list (ibuffer) |

### Code (LSP)
| Key | Does |
|---|---|
| `gd` | go to definition |
| `gr` | references |
| `gI` | go to implementation |
| `gy` | go to type definition |
| `gD` | go to declaration |
| `C-o` / `C-i` | back / forward after any jump |
| `K` | documentation for the symbol |
| `SPC c a` | code action (quick fixes, generate, …) |
| `SPC c r` | rename symbol |
| `SPC c f` | format buffer (or the selection) |
| `SPC c o` | organize imports |
| `]d` / `[d` | next / previous diagnostic |
| `]e` / `[e` | next / previous error only |
| `SPC x x` / `SPC x X` | diagnostics list: file / project |
| `SPC c l` | restart the language server |

Completion pops up while you type:
- `C-j`/`C-k` or `C-n`/`C-p` to move,
- `C-y` or `RET` to accept.

### Debug (`SPC d`, as in LazyVim's DAP extra)
| Key | Does |
|---|---|
| `SPC d b` | toggle breakpoint (`SPC d B` conditional, `SPC d l` log point) |
| `SPC d c` | **start** (choose a config) / continue |
| `SPC d O` / `SPC d i` / `SPC d o` | step over / into / out |
| `SPC d e` | evaluate an expression |
| `SPC d w` | watch |
| `SPC d r` | REPL |
| `SPC d u` | panels (locals, stack, breakpoints) |
| `SPC d t` | stop debugging |

**Start configs** (offered by `SPC d c`):

| Config | Use it to |
|---|---|
| `swift-lldb` | Debug Swift: runs a binary from `.build/debug/` (asks which, if there are several). Build first with `SPC m b`. |
| `dlv` | Debug Go: the package at the project root. |

To pass arguments, add them in the `SPC d c` prompt, e.g. `swift-lldb :args ["--dry-run"]`, or set `dape-command` in `.dir-locals.el` (below).

### Build, run, test (`SPC m`)
| Key | Does |
|---|---|
| `SPC m b` / `SPC m t` | Build / test at the project root: `swift build` / `swift test`, or `go build ./...` / `go test ./...`. Press `C-u` first to edit the command. Errors are clickable; `]q` / `[q` go through them. |
| `SPC m r` | Run: `swift run` or `go run .`, in a terminal buffer so TUIs work. `C-u` first to add flags. |
| `SPC m c` | Any command, in the same clickable-errors buffer |

The project root is the nearest folder with a `Package.swift` or `go.mod`.

Go files are formatted with gofmt, and their imports organised, on every save. Swift: format by hand with `SPC c f`.

**Per-project commands.** Put a `.dir-locals.el` at the project root. It can set:
- `devbox-build-command`
- `devbox-test-command`
- `devbox-run-command`
- `dape-command` (for `SPC d c`)

The first time Emacs reads one, it asks whether to apply the values: press `!` to always allow them. Example:

```elisp
((nil . ((devbox-run-command . "swift run deploy --config test/deploy.devbox.toml")
         (dape-command . (swift-lldb :args ["--config" "test/deploy.devbox.toml" "--dry-run"])))))
```

### Copilot (`SPC a`)
| Key | Does |
|---|---|
| (grey text while typing) | Copilot's suggestion. `TAB` accepts it all, `M-f` the next word, `M-e` the line. `M-n` / `M-p` cycle through alternatives. Keep typing to ignore it. |
| `SPC a a` | Turn inline suggestions on/off in this buffer |
| `SPC a c` | Copilot CLI (chat and agent) in a terminal at the project root |
| `SPC a l` | Sign in: it shows a code. Enter it at https://github.com/login/device on Windows. |
| `SPC a d` | Diagnose: shows whether you're signed in and the server is running |

If the CLI says it's disabled, the Copilot policy of the account or organisation that gives you Copilot has to allow the Copilot CLI.

### Git, terminal, quit
| Key | Does |
|---|---|
| `SPC g g` | magit, the git UI. Inside it, `?` lists everything. |
| `SPC g b` / `SPC g f` / `SPC g d` | blame / file history / diff of this file |
| `SPC f t` / `SPC f T` | terminal at the project root / here. Type in insert mode; `Esc` to scroll. |
| `SPC f c` | open this Emacs config |
| `SPC q q` / `SPC q Q` | close the window / quit Emacs completely |

---

## Good to know

- **Sourcekit-LSP needs a build.** In a fresh Swift package, `gd` and completion on dependencies (e.g. Citadel) work after the first `SPC m b`, because sourcekit-lsp reads the build's index.
- **Line endings:** `.gitattributes` keeps every file here LF, even on a Windows checkout. A CRLF in a shell script or `init.el` breaks it inside Linux.
- **A new tool for every project?** Add it to the `Containerfile`; that's the one place. Project-specific setup belongs in that project's `devcontainer.json` (`postCreateCommand`).
