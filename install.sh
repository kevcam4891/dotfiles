#!/bin/bash
# install.sh — links shared config (zsh, git) from this repo into $HOME.
# Works on ANY machine (Mac or Linux). Mac-only setup lives in mac/bootstrap-mac.sh.
# Safe to re-run.
set -e

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
echo "Installing dotfiles from $DOTFILES"

# link <repo path> <target in $HOME>
# Existing real files/folders are moved aside to <target>.bak-<timestamp>, never deleted.
link() {
  local src="$DOTFILES/$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    echo "  ok       $dest"
    return
  fi
  if [ -L "$dest" ]; then
    rm "$dest"
  elif [ -e "$dest" ]; then
    local bak="$dest.bak-$(date +%Y%m%d-%H%M%S)"
    mv "$dest" "$bak"
    echo "  backup   $dest -> $bak"
  fi
  ln -s "$src" "$dest"
  echo "  linked   $dest -> $src"
}

# --- Zsh ---
# ~/.zshrc stays a local file (for machine-specific settings and secrets);
# it just sources the shared config from this repo.
SOURCE_LINE="source $DOTFILES/zsh/zshrc"
if [ -f "$HOME/.zshrc" ] && grep -qF "$SOURCE_LINE" "$HOME/.zshrc"; then
  echo "  ok       ~/.zshrc sources dotfiles"
else
  printf '\n# Dotfiles\n%s\n' "$SOURCE_LINE" >> "$HOME/.zshrc"
  echo "  updated  ~/.zshrc now sources dotfiles"
fi

# --- Git ---
# Move an existing real ~/.gitconfig to ~/.gitconfig.local so name/email are kept.
if [ -f "$HOME/.gitconfig" ] && [ ! -L "$HOME/.gitconfig" ] && [ ! -e "$HOME/.gitconfig.local" ]; then
  mv "$HOME/.gitconfig" "$HOME/.gitconfig.local"
  echo "  moved    ~/.gitconfig -> ~/.gitconfig.local (your name/email are kept there)"
fi
link git/gitconfig "$HOME/.gitconfig"
if ! git config --global --includes user.email >/dev/null 2>&1; then
  echo "  NOTE     set your git identity:  git config --file ~/.gitconfig.local user.email you@example.com"
fi

echo "Done!"
