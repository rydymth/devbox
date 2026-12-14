#!/usr/bin/env bash
# Runs once inside the devbox after it is created:
#   locally by devbox.ps1 (up / rebuild), in a codespace as postCreateCommand.
set -uo pipefail

echo "== Emacs"
# ~/.emacs.d keeps history and state; refresh the two stubs that load the real config.
mkdir -p ~/.emacs.d && cp /opt/devbox/emacs-home/*.el ~/.emacs.d/ && echo "ok"

echo "== git"
# safe.directory: a checkout's owner id may differ from root's (Windows mount, codespace).
git config --global --get-all safe.directory | grep -qx '\*' || git config --global --add safe.directory '*'
if [ "${CODESPACES:-}" = "true" ]; then
  # Codespaces sets your name, email and a GitHub credential helper itself.
  echo "ok (codespace: git identity and GitHub sign-in come from Codespaces)"
else
  # Locally, your Windows ~/.gitconfig is mounted read-only; include it.
  if [ -f /run/devbox/gitconfig ] && ! git config --global --get-all include.path | grep -qx /run/devbox/gitconfig; then
    git config --global --add include.path /run/devbox/gitconfig
  fi
  # (core.fileMode=false / core.autocrlf=true come from GIT_CONFIG_* env set on the container)
  echo "ok"
fi

if [ "${CODESPACES:-}" != "true" ]; then
  echo "== SSH keys"
  # The Windows mount shows keys as 0755 and ssh refuses loose keys, so copy them in.
  if [ -d /run/devbox/ssh ]; then
    mkdir -p ~/.ssh && chmod 700 ~/.ssh
    for f in /run/devbox/ssh/*; do
      [ -f "$f" ] || continue
      [ -e ~/.ssh/"$(basename "$f")" ] || cp "$f" ~/.ssh/
    done
    chmod 600 ~/.ssh/* 2>/dev/null
    chmod 644 ~/.ssh/*.pub ~/.ssh/known_hosts 2>/dev/null
    echo "copied (a Windows path in ~/.ssh/config, e.g. IdentityFile C:\\..., will not work here)"
  else
    echo "!! none mounted (%USERPROFILE%\\.ssh) - git over SSH will not work"
  fi
fi

echo "== Copilot"
if [ -s ~/.config/github-copilot/apps.json ] || [ -s ~/.config/github-copilot/hosts.json ]; then
  echo "signed in (Emacs)"
else
  echo "not signed in yet: in Emacs press SPC a l; for the CLI, SPC a c then /login"
fi

echo
echo "Ready. Type 'devbox-help'."
