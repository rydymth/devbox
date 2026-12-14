;;; init.el --- devbox Emacs: terminal, Vim keys, LSP, debugging  -*- lexical-binding: t; -*-
;;
;; Terminal Emacs (emacs -nw / emacsclient -t) set up to feel like your LazyVim, for
;; Swift and Go: Vim editing (evil), SPC leader with which-key, LSP (eglot),
;; debugging (dape), fuzzy everything (vertico + consult), git (magit), terminal (eat),
;; GitHub Copilot.
;;
;; Sections (search for ";;;; "):
;;   Packages, Basics, Evil, Completion, Projects & buffers, Languages & LSP,
;;   Debugging, Git & terminal, Helpers, Keys
;;
;; /opt/devbox/emacs is this repo's emacs/ folder: bind-mounted locally (devbox.ps1),
;; linked to the dotfiles clone in a codespace (install.sh). Edit it (SPC f c), then
;; restart Emacs (SPC q Q, then reopen) or evaluate the changed form.

;;;; Packages

(require 'package)
(setq package-archives
      '(("gnu"    . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa"  . "https://melpa.org/packages/"))
      ;; Prefer the curated archives; MELPA only for what is not in them.
      package-archive-priorities '(("gnu" . 3) ("nongnu" . 2) ("melpa" . 1)))
(unless (bound-and-true-p package--initialized)
  (package-initialize))
;; The image build fetches the archive index once; normal starts need no network.
(unless package-archive-contents
  (package-refresh-contents))
(require 'use-package)

;;;; Basics

(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(load custom-file t t)

(setq make-backup-files nil
      create-lockfiles nil            ; no .#file lock files next to your sources
      ring-bell-function #'ignore
      use-short-answers t
      confirm-kill-processes nil
      scroll-margin 6                 ; nvim: scrolloff = 6
      scroll-conservatively 101
      read-process-output-max (* 1024 1024)   ; LSP servers send big replies
      require-final-newline t
      display-line-numbers-type 'relative)    ; nvim: relativenumber
(setq-default indent-tabs-mode nil)

(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(add-hook 'text-mode-hook #'display-line-numbers-mode)
(add-hook 'prog-mode-hook #'hs-minor-mode)   ; folding: za / zc / zo / zR / zM
(column-number-mode 1)
(electric-pair-mode 1)
(savehist-mode 1)
(save-place-mode 1)
(recentf-mode 1)
(setq recentf-max-saved-items 300)

;; Files also change outside Emacs (git, Copilot CLI, the Windows side of a local mount,
;; where inotify events do not cross): poll.
(setq auto-revert-use-notify nil
      auto-revert-interval 2
      global-auto-revert-non-file-buffers t)
(global-auto-revert-mode 1)

;; H / L and [b / ]b skip *special* buffers (messages, LSP logs, ...).
(setq switch-to-prev-buffer-skip-regexp '("\\`\\*.*\\*\\'"))

(unless noninteractive
  (xterm-mouse-mode 1)                ; mouse clicks and wheel in the terminal
  (load-theme 'modus-vivendi t))

;;;; Evil: Vim keys

(use-package evil
  :ensure t
  :init
  (setq evil-want-integration t
        evil-want-keybinding nil      ; evil-collection supplies Vim keys for other modes
        evil-want-C-u-scroll t
        evil-want-Y-yank-to-eol t     ; Neovim default: Y = y$
        evil-undo-system 'undo-redo   ; u / C-r
        evil-search-module 'evil-search
        evil-split-window-below t
        evil-vsplit-window-right t
        evil-toggle-key "C-M-z"       ; leave C-z to suspend, as in Vim
        evil-symbol-word-search t)    ; * and # match whole symbols (foo_bar, fooBar)
  :config
  (evil-mode 1)
  ;; LSP and search jumps go on the jump list, so C-o / C-i bring you back.
  (dolist (cmd '(xref-find-definitions xref-find-references
                 eglot-find-implementation eglot-find-typeDefinition eglot-find-declaration
                 consult-line consult-ripgrep consult-imenu consult-eglot-symbols
                 consult-flymake avy-goto-char-timer))
    (evil-add-command-properties cmd :jump t)))

(use-package evil-collection
  :ensure t
  :after evil
  :config
  (evil-collection-init))

(use-package evil-surround            ; ys / cs / ds / visual S, plus LazyVim's gsa / gsd / gsr
  :ensure t
  :after evil
  :config
  (global-evil-surround-mode 1))

(use-package evil-commentary          ; gc{motion}, gcc
  :ensure t
  :after evil
  :config
  (evil-commentary-mode 1))

(use-package avy                      ; s = jump anywhere on screen (LazyVim's flash)
  :ensure t
  :config
  (setq avy-timeout-seconds 0.35))

;; Yanks reach the Windows clipboard through the terminal (OSC 52), like
;; clipboard=unnamedplus did in nvim. Paste from Windows with the terminal's own paste.
(use-package clipetty
  :ensure t
  :config
  (unless noninteractive
    (global-clipetty-mode 1)))

;;;; Completion and navigation

(use-package vertico                  ; vertical fuzzy list for every prompt
  :ensure t
  :init
  (vertico-mode 1)
  :config
  (setq vertico-cycle t
        vertico-count 15)
  (keymap-set vertico-map "C-j" #'vertico-next)
  (keymap-set vertico-map "C-k" #'vertico-previous))

(use-package orderless                ; space-separated words match in any order
  :ensure t
  :init
  (setq completion-styles '(orderless basic)
        completion-category-defaults nil
        completion-category-overrides '((file (styles basic partial-completion)))))

(use-package marginalia               ; details next to each candidate
  :ensure t
  :init
  (marginalia-mode 1))

(use-package consult                  ; the Telescope of Emacs
  :ensure t
  :init
  ;; Several definitions / references open in the same fuzzy list, with preview.
  (setq xref-show-xrefs-function #'consult-xref
        xref-show-definitions-function #'consult-xref)
  :config
  (setq consult-narrow-key "<"))

;; Esc leaves any prompt, as in Vim.
(keymap-set minibuffer-local-map "<escape>" #'keyboard-escape-quit)

(use-package company                  ; completion popup while typing
  :ensure t
  :init
  (global-company-mode 1)
  :config
  (setq company-minimum-prefix-length 1
        company-idle-delay 0.1
        company-selection-wrap-around t
        company-tooltip-align-annotations t)
  (keymap-set company-active-map "C-y" #'company-complete-selection)  ; blink.cmp's accept
  (keymap-set company-active-map "C-j" #'company-select-next)
  (keymap-set company-active-map "C-k" #'company-select-previous))

(use-package which-key                ; shows what the next key does, after SPC and others
  :ensure t
  :init
  (which-key-mode 1)
  :config
  (setq which-key-idle-delay 0.3))

;;;; Projects and buffers

(use-package project
  :ensure nil
  :config
  ;; A folder holding a go.mod or Package.swift is its own project, even inside a bigger
  ;; repo (or outside any repo): file finding, grep, build and LSP use that folder.
  (setq project-vc-extra-root-markers '("go.mod" "Package.swift")
        project-switch-commands #'project-find-file))

(use-package editorconfig             ; each repo's .editorconfig (indent, line endings)
  :ensure t
  :config
  (editorconfig-mode 1))

;;;; Languages and LSP

(use-package go-mode
  :ensure t)

(use-package swift-mode               ; LSP: sourcekit-lsp, from the Swift toolchain
  :ensure t
  :config
  (setq swift-mode:basic-offset 4))

(use-package markdown-mode
  :ensure t)

(use-package dockerfile-mode
  :ensure t
  :mode ("Containerfile\\'" "Dockerfile\\'"))

(use-package yaml-mode                ; GitHub workflows, compose files
  :ensure t)

;; JSON (devcontainer.json, Package.resolved) and TOML use Emacs' built-in modes.
(add-to-list 'auto-mode-alist '("\\.jsonc?\\'" . js-json-mode))

(use-package eglot
  :ensure nil                         ; built into Emacs 29
  :hook ((go-mode swift-mode) . eglot-ensure)
  :config
  (setq eglot-autoshutdown t          ; stop a server when its last buffer closes
        eglot-sync-connect nil        ; never freeze while a server starts
        eglot-connect-timeout 120     ; the first sourcekit-lsp start indexes the package
        eglot-extend-to-xref t        ; files reached by goto-definition stay in LSP
        eglot-events-buffer-size 0)   ; no protocol log: faster
  ;; Go: gopls is eglot's default. Swift: the toolchain's sourcekit-lsp.
  (add-to-list 'eglot-server-programs '(swift-mode . ("sourcekit-lsp"))))

(use-package consult-eglot            ; SPC s S: symbols across the whole project
  :ensure t
  :after (consult eglot))

;;;; Debugging (dape: VS Code's debug adapters, inside Emacs)

(defun devbox-project-root-dir ()
  "Absolute project root, for debug sessions."
  (expand-file-name (devbox--project-root)))

(defun devbox-swift-executable ()
  "An executable from the Swift Debug build (.build/debug/<name>). Build first: SPC m b."
  (let* ((dir (expand-file-name ".build/debug/" (devbox--project-root)))
         (exes (and (file-directory-p dir)
                    (seq-filter (lambda (f)
                                  (and (file-regular-p f) (file-executable-p f)
                                       ;; skip test bundles (x.xctest) and other dotted names
                                       (not (string-match-p "\\." (file-name-nondirectory f)))))
                                (directory-files dir t "\\`[^.]")))))
    (cond ((null exes) (user-error "Nothing in .build/debug yet: build first (SPC m b)"))
          ((cdr exes) (completing-read "Which executable? " exes nil t))
          (t (car exes)))))

(use-package dape
  :ensure t
  :config
  (setq dape-buffer-window-arrangement 'right)
  ;; Go: dape's built-in `dlv' config (delve) debugs the package at the project root.
  ;; Swift: run the Debug build under the toolchain's lldb-dap. Add arguments in the
  ;; SPC d c prompt (e.g. :args ["--dry-run"]) or in the project's .dir-locals.el.
  (add-to-list 'dape-configs
               '(swift-lldb
                 modes (swift-mode)
                 ensure dape-ensure-command
                 command "lldb-dap"
                 :type "lldb-dap"
                 :request "launch"
                 :cwd devbox-project-root-dir
                 :program devbox-swift-executable
                 :args [])))

;;;; Git and terminal

(use-package magit                    ; replaces lazygit: SPC g g
  :ensure t
  :config
  (setq magit-display-buffer-function #'magit-display-buffer-same-window-except-diff-v1))

(use-package eat                      ; terminal inside Emacs: SPC f t
  :ensure t
  :config
  ;; Keep the buffer when a program ends, so the output of SPC m r stays readable.
  (setq eat-kill-buffer-on-exit nil))

;;;; Copilot

;; Inline suggestions (grey "ghost text") while you type in insert mode. Sign in once with
;; SPC a l; the sign-in lives in ~/.config/github-copilot. While a suggestion shows:
;;   TAB accept all   M-f accept a word   M-e accept a line   M-n / M-p other suggestions
(use-package copilot
  :ensure t
  :hook (prog-mode . copilot-mode)
  :config
  (setq copilot-indent-offset-warning-disable t
        copilot-max-char-warning-disable t)
  (keymap-set copilot-completion-map "M-f" #'copilot-accept-completion-by-word)
  (keymap-set copilot-completion-map "M-e" #'copilot-accept-completion-by-line))

(defun devbox-copilot-cli ()
  "GitHub Copilot CLI (chat / agent) in a terminal buffer at the project root."
  (interactive)
  (let ((default-directory (devbox--project-root)))
    (eat "copilot" t)))

;;;; Helpers (commands used by the keys below)

(defun devbox-open-config ()
  "Open this file."
  (interactive)
  (find-file (expand-file-name "init.el" (or (getenv "DEVBOX_EMACS_DIR") "/opt/devbox/emacs"))))

(defun devbox-kill-other-buffers ()
  "Close every file buffer except the current one (LazyVim: <leader>bo)."
  (interactive)
  (dolist (b (buffer-list))
    (when (and (buffer-file-name b) (not (eq b (current-buffer))))
      (kill-buffer b))))

(defun devbox-grep-word ()
  "Grep the project for the symbol under the cursor."
  (interactive)
  (consult-ripgrep nil (thing-at-point 'symbol t)))

(defun devbox-project-diagnostics ()
  "Diagnostics of every open file in the project, in a fuzzy list."
  (interactive)
  (consult-flymake t))

(defun devbox-next-error ()
  "Next LSP error (skips warnings)."
  (interactive)
  (flymake-goto-next-error 1 '(:error) t))

(defun devbox-prev-error ()
  "Previous LSP error (skips warnings)."
  (interactive)
  (flymake-goto-prev-error 1 '(:error) t))

(defun devbox-debug-continue ()
  "Continue the debug session, or start one if none is running."
  (interactive)
  (condition-case nil
      (call-interactively #'dape-continue)
    (error (call-interactively #'dape))))

;; SPC m b / t / r work out what kind of project they are in. A project can say
;; exactly what to run in its .dir-locals.el (see README: "Per-project commands").
(defvar-local devbox-build-command nil "Build command for this project, from .dir-locals.el.")
(defvar-local devbox-test-command nil "Test command for this project, from .dir-locals.el.")
(defvar-local devbox-run-command nil "Run command for this project, from .dir-locals.el (runs in a terminal buffer).")
(dolist (var '(devbox-build-command devbox-test-command devbox-run-command))
  (put var 'safe-local-variable #'stringp))

(defun devbox--project-root ()
  "The project root (where the go.mod or Package.swift is), or the current folder."
  (if-let ((proj (project-current))) (project-root proj) default-directory))

(defun devbox--project-kind ()
  "go or swift, from the marker file at the project root; nil when neither."
  (let ((root (devbox--project-root)))
    (cond ((file-exists-p (expand-file-name "go.mod" root)) 'go)
          ((file-exists-p (expand-file-name "Package.swift" root)) 'swift))))

(defun devbox--default-command (what)
  "The default build/test/run command (WHAT) for this kind of project."
  (pcase (cons (devbox--project-kind) what)
    ('(go . build) "go build ./...")   ('(go . test) "go test ./...")   ('(go . run) "go run .")
    ('(swift . build) "swift build")   ('(swift . test) "swift test")   ('(swift . run) "swift run")
    (_ (user-error "No go.mod or Package.swift at %s: set devbox-%s-command in .dir-locals.el, or use SPC m c"
                   (devbox--project-root) what))))

(defun devbox--compile-at-root (cmd)
  "Run CMD at the project root in a compilation buffer (errors are clickable).
With C-u, edit the command first."
  (let ((default-directory (devbox--project-root)))
    (when current-prefix-arg (setq cmd (read-shell-command "Command: " cmd)))
    (compile cmd)))

(defun devbox-build ()
  "Build: the project's devbox-build-command, else go build / swift build. C-u: edit."
  (interactive)
  (devbox--compile-at-root (or devbox-build-command (devbox--default-command 'build))))

(defun devbox-test ()
  "Test: the project's devbox-test-command, else go test / swift test. C-u: edit."
  (interactive)
  (devbox--compile-at-root (or devbox-test-command (devbox--default-command 'test))))

(defun devbox-run ()
  "Run: the project's devbox-run-command, else `go run .' / `swift run'.
Runs in a terminal buffer, so TUIs work. C-u: edit the command first."
  (interactive)
  (let ((cmd (or devbox-run-command (devbox--default-command 'run)))
        (default-directory (devbox--project-root)))
    (when current-prefix-arg (setq cmd (read-shell-command "Command: " cmd)))
    (eat cmd t)))

(defun devbox--go-before-save ()
  "Organize imports and gofmt on save, as every Go project expects."
  (when (and (fboundp 'eglot-managed-p) (eglot-managed-p))
    (ignore-errors (eglot-code-action-organize-imports (point-min) (point-max)))
    (eglot-format-buffer)))
(add-hook 'go-mode-hook
          (lambda () (add-hook 'before-save-hook #'devbox--go-before-save nil t)))

;;;; Keys: SPC leader, laid out like LazyVim

(use-package general
  :ensure t
  :config
  (general-create-definer devbox-leader
    :states '(normal visual motion)
    :keymaps 'override                ; wins over every mode's own SPC binding
    :prefix "SPC")

  (devbox-leader
    "SPC" '(project-find-file :which-key "find file (project)")
    ","   '(consult-buffer :which-key "buffers")
    "/"   '(consult-ripgrep :which-key "grep (project)")
    ":"   '(execute-extended-command :which-key "M-x")
    "`"   '(evil-switch-to-windows-last-buffer :which-key "other buffer")
    "e"   '(dired-jump :which-key "explorer (this file)")
    "E"   '(project-dired :which-key "explorer (project root)")
    "-"   '(evil-window-split :which-key "split below")
    "|"   '(evil-window-vsplit :which-key "split right")
    "l"   '(list-packages :which-key "packages")
    "n"   '(view-echo-area-messages :which-key "messages")

    "f"   '(:ignore t :which-key "file")
    "f f" '(project-find-file :which-key "find file (project)")
    "f F" '(find-file :which-key "find file (any folder)")
    "f r" '(consult-recent-file :which-key "recent files")
    "f b" '(consult-buffer :which-key "buffers")
    "f p" '(project-switch-project :which-key "switch project")
    "f s" '(save-buffer :which-key "save")
    "f c" '(devbox-open-config :which-key "Emacs config")
    "f t" '(eat-project :which-key "terminal (project)")
    "f T" '(eat :which-key "terminal (here)")

    "b"   '(:ignore t :which-key "buffer")
    "b b" '(evil-switch-to-windows-last-buffer :which-key "other buffer")
    "b d" '(kill-current-buffer :which-key "close buffer")
    "b D" '(kill-buffer-and-window :which-key "close buffer + window")
    "b o" '(devbox-kill-other-buffers :which-key "close other buffers")
    "b i" '(ibuffer :which-key "buffer list")
    "b r" '(revert-buffer-quick :which-key "reload from disk")
    "b s" '(scratch-buffer :which-key "scratch")

    "s"   '(:ignore t :which-key "search")
    "s g" '(consult-ripgrep :which-key "grep (project)")
    "s w" '(devbox-grep-word :which-key "grep word under cursor")
    "s b" '(consult-line :which-key "lines in buffer")
    "s s" '(consult-imenu :which-key "symbols (buffer)")
    "s S" '(consult-eglot-symbols :which-key "symbols (project)")
    "s d" '(consult-flymake :which-key "diagnostics (buffer)")
    "s D" '(devbox-project-diagnostics :which-key "diagnostics (project)")
    "s m" '(consult-mark :which-key "marks")
    "s o" '(consult-outline :which-key "outline")
    "s r" '(project-query-replace-regexp :which-key "replace in project")
    "s k" '(describe-bindings :which-key "all keys")
    "s h" '(describe-symbol :which-key "help on a symbol")

    "c"   '(:ignore t :which-key "code")
    "c a" '(eglot-code-actions :which-key "code action")
    "c r" '(eglot-rename :which-key "rename")
    "c f" '(eglot-format :which-key "format (buffer / selection)")
    "c o" '(eglot-code-action-organize-imports :which-key "organize imports")
    "c d" '(display-local-help :which-key "diagnostic at cursor")
    "c l" '(eglot-reconnect :which-key "restart LSP")
    "c L" '(eglot-shutdown :which-key "stop LSP")

    "x"   '(:ignore t :which-key "diagnostics")
    "x x" '(flymake-show-buffer-diagnostics :which-key "this file")
    "x X" '(flymake-show-project-diagnostics :which-key "project")

    "g"   '(:ignore t :which-key "git")
    "g g" '(magit-status :which-key "status (magit)")
    "g b" '(magit-blame-addition :which-key "blame")
    "g l" '(magit-log-current :which-key "log")
    "g f" '(magit-log-buffer-file :which-key "file history")
    "g d" '(magit-diff-buffer-file :which-key "diff this file")

    "d"   '(:ignore t :which-key "debug")
    "d c" '(devbox-debug-continue :which-key "continue / start")
    "d b" '(dape-breakpoint-toggle :which-key "breakpoint")
    "d B" '(dape-breakpoint-expression :which-key "conditional breakpoint")
    "d l" '(dape-breakpoint-log :which-key "log point")
    "d D" '(dape-breakpoint-remove-all :which-key "remove all breakpoints")
    "d O" '(dape-next :which-key "step over")
    "d i" '(dape-step-in :which-key "step into")
    "d o" '(dape-step-out :which-key "step out")
    "d p" '(dape-pause :which-key "pause")
    "d R" '(dape-restart :which-key "restart")
    "d t" '(dape-quit :which-key "terminate")
    "d r" '(dape-repl :which-key "REPL")
    "d u" '(dape-info :which-key "debug panels")
    "d w" '(dape-watch-dwim :which-key "watch")
    "d e" '(dape-evaluate-expression :which-key "evaluate")

    "m"   '(:ignore t :which-key "build / run")
    "m b" '(devbox-build :which-key "build (C-u: edit)")
    "m t" '(devbox-test :which-key "test (C-u: edit)")
    "m r" '(devbox-run :which-key "run (C-u: edit)")
    "m c" '(compile :which-key "any command")

    "a"   '(:ignore t :which-key "AI (Copilot)")
    "a a" '(copilot-mode :which-key "inline suggestions on/off")
    "a c" '(devbox-copilot-cli :which-key "Copilot CLI (chat/agent)")
    "a l" '(copilot-login :which-key "sign in")
    "a d" '(copilot-diagnose :which-key "diagnose")

    "q"   '(:ignore t :which-key "quit")
    "q q" '(save-buffers-kill-terminal :which-key "close this window (daemon stays)")
    "q Q" '(save-buffers-kill-emacs :which-key "quit Emacs completely")

    "u"   '(:ignore t :which-key "toggle")
    "u w" '(visual-line-mode :which-key "word wrap")
    "u l" '(display-line-numbers-mode :which-key "line numbers"))

  ;; Whole keymaps under the leader: SPC w (windows), SPC p (project), SPC h (help).
  (devbox-leader
    "w" evil-window-map
    "p" project-prefix-map
    "h" help-map)
  (which-key-add-key-based-replacements "SPC w" "window" "SPC p" "project" "SPC h" "help")
  (keymap-set evil-window-map "d" #'evil-window-delete)    ; LazyVim: <leader>wd
  (keymap-set evil-window-map "m" #'delete-other-windows)  ; LazyVim: <leader>wm

  ;; LSP navigation and LazyVim's non-leader keys.
  (general-define-key
   :states '(normal motion)
   "gd" 'xref-find-definitions
   "gr" 'xref-find-references
   "gI" 'eglot-find-implementation
   "gy" 'eglot-find-typeDefinition
   "gD" 'eglot-find-declaration
   "K"  'eldoc-doc-buffer
   "]d" 'flymake-goto-next-error
   "[d" 'flymake-goto-prev-error
   "]e" 'devbox-next-error
   "[e" 'devbox-prev-error
   "]q" 'next-error
   "[q" 'previous-error
   "]b" 'next-buffer
   "[b" 'previous-buffer)

  (general-define-key
   :states 'normal
   "H"   'previous-buffer
   "L"   'next-buffer
   "C-h" 'evil-window-left
   "C-j" 'evil-window-down
   "C-k" 'evil-window-up
   "C-l" 'evil-window-right
   "gsd" 'evil-surround-delete
   "gsr" 'evil-surround-change)

  (general-define-key
   :states '(normal visual)
   "s"   'evil-avy-goto-char-timer
   "gsa" 'evil-surround-region))

;; Normal garbage collection once started.
(add-hook 'emacs-startup-hook (lambda () (setq gc-cons-threshold (* 64 1024 1024))))

;;; init.el ends here
