#!/usr/bin/env bash
# Codespaces dotfiles hook. Set this repo as your dotfiles repository
# (github.com/settings/codespaces → Dotfiles) and every new codespace runs this script.
#
# Inside the devbox image: points Emacs at this clone's emacs/ folder, so a codespace always
# uses your latest pushed config, without waiting for a new image. Anywhere else: nothing.
# In a codespace of the devbox repo itself, it uses that checkout instead, so you can edit
# the config and push it from there.
set -euo pipefail

if [ ! -d /opt/devbox/elpa ]; then
  echo "devbox dotfiles: not running in the devbox image, nothing to do"
  exit 0
fi

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
src="$here/emacs"
if [ "${GITHUB_REPOSITORY:-}" != "" ] && [ "${GITHUB_REPOSITORY##*/}" = "devbox" ] \
   && [ -f /workspaces/devbox/emacs/init.el ]; then
  src=/workspaces/devbox/emacs
fi
[ -f "$src/init.el" ] || { echo "devbox dotfiles: no $src/init.el, keeping the image's config"; exit 0; }

# The image's copy becomes a link to the clone. Packages stay in /opt/devbox/elpa; a package
# that only the newer config asks for is installed on the next Emacs start.
rm -rf /opt/devbox/emacs
ln -s "$src" /opt/devbox/emacs
mkdir -p ~/.emacs.d && cp "$here/emacs-home/"*.el ~/.emacs.d/
emacsclient -e '(kill-emacs)' >/dev/null 2>&1 || true   # a running server reloads on next `e`
echo "devbox dotfiles: Emacs config -> $src"
