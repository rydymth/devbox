;;; early-init.el --- devbox: runs before packages and the UI  -*- lexical-binding: t; -*-

;; Packages are baked into the image under /opt/devbox/elpa, not into ~/.emacs.d
;; (a volume that only keeps history and state). Rebuilding the image therefore
;; always brings exactly the package set init.el asks for.
(setq package-user-dir "/opt/devbox/elpa")

;; Packages are compiled to native code in the background the first time they load,
;; and that prints harmless warnings about the packages' own docstrings. Record them
;; in *Warnings* (SPC , then type Warnings) instead of popping a window up mid-work.
;; The compiled files are kept in ~/.emacs.d/eln-cache (a volume), so this is a one-off.
(setq native-comp-async-report-warnings-errors 'silent)

;; Start fast: no garbage collection while starting; init.el sets a normal value at the end.
(setq gc-cons-threshold most-positive-fixnum)

;; Terminal only: no menu bar, no splash screen.
(menu-bar-mode -1)
(setq inhibit-startup-screen t
      initial-scratch-message nil)

;;; early-init.el ends here
