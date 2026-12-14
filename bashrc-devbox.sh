# devbox shell helpers (sourced from ~/.bashrc)

# One Emacs server per container: the first `e` starts it, later ones open in ~1 s
# and share buffers. Commit messages from git open in it too.
export EDITOR='emacsclient -t -a ""' VISUAL='emacsclient -t -a ""'
alias e='emacsclient -t -a ""'
alias ekill='emacsclient -e "(kill-emacs)"'
alias lg=lazygit

devbox-help() {
  cat <<'TXT'
  e [file|dir]   Emacs in this terminal (starts the Emacs server the first time)
  ekill          stop the Emacs server (after editing init.el, for a clean restart)
  lg             lazygit (Emacs has magit: SPC g g)
  copilot        Copilot CLI (in Emacs: SPC a c)
  tmux           split terminal: Ctrl-a |  /  Ctrl-a -   (prefix is Ctrl-a)

  In Emacs, press SPC and wait: which-key lists everything. Cheat sheet: the devbox README.
  Swift: swift build / test / run      Go: go build ./... / go test ./... / go run .
TXT
}
