#!/bin/bash
# bootstrap-mac.sh — set up a Mac from scratch (macOS ONLY).
#
# On a brand-new Mac, paste this into Terminal:
#   curl -fsSL https://raw.githubusercontent.com/kevcam4891/dotfiles/main/mac/bootstrap-mac.sh | bash
# Or, if the repo is already cloned:
#   bash ~/dotfiles/mac/bootstrap-mac.sh
#
# Safe to re-run: every step skips what's already done.
set -euo pipefail

if [ "$(uname -s)" != "Darwin" ]; then
  echo "This script is for macOS only. On Linux, clone the repo and run ./install.sh instead."
  exit 1
fi

DOTFILES="$HOME/dotfiles"
REPO_HTTPS="https://github.com/kevcam4891/dotfiles.git"
REPO_SSH="git@github.com:kevcam4891/dotfiles.git"

# Prompts read from the keyboard even when this script is piped from curl
ask() { local a; read -rp "$1 [y/N] " a </dev/tty; [[ "$a" == [yY]* ]]; }
step() { printf '\n==> %s\n' "$1"; }

# 1. Apple command line tools (git, compilers)
step "Xcode command line tools"
if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install
  echo "Finish the installer window that just opened, then run this script again."
  exit 0
fi
echo "already installed"

# 2. Homebrew
step "Homebrew"
if [ ! -x /opt/homebrew/bin/brew ]; then
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/tty
fi
eval "$(/opt/homebrew/bin/brew shellenv)"
grep -qF 'brew shellenv' "$HOME/.zprofile" 2>/dev/null \
  || echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zprofile"
brew --version | head -1

# 3. This repo (cloned over HTTPS so it works before SSH keys exist)
step "dotfiles repo"
if [ ! -d "$DOTFILES/.git" ]; then
  git clone "$REPO_HTTPS" "$DOTFILES"
else
  # The default branch was renamed master -> main; fix up clones made before that
  git -C "$DOTFILES" fetch -q --prune origin || true
  if [ "$(git -C "$DOTFILES" branch --show-current)" = "master" ] \
     && git -C "$DOTFILES" show-ref -q --verify refs/remotes/origin/main; then
    git -C "$DOTFILES" branch -m master main
    git -C "$DOTFILES" branch -u origin/main main
    git -C "$DOTFILES" remote set-head origin -a >/dev/null
    echo "switched local branch master -> main"
  fi
  # Get the latest version; never touches local edits (fast-forward only)
  git -C "$DOTFILES" pull --ff-only -q && echo "already at $DOTFILES (updated)" \
    || echo "already at $DOTFILES (couldn't update; using the local copy as-is)"
fi

# 4. Shared config (zsh, git) — same script used on Linux
step "Shared config"
bash "$DOTFILES/install.sh"

# 4a. Git name and email. Saved to ~/.gitconfig.local, not with `git config --global`:
# ~/.gitconfig is a link into this repo, so --global would edit the shared git/gitconfig.
# Anything already set is kept.
step "Git identity"
git config --global --includes user.name >/dev/null \
  || git config --file "$HOME/.gitconfig.local" user.name "Kevin Campbell"
git config --global --includes user.email >/dev/null \
  || git config --file "$HOME/.gitconfig.local" user.email "kevin@examspark.com"
echo "$(git config --global --includes user.name) <$(git config --global --includes user.email)>"

# 4b. Oh My Zsh (loaded by zsh/zshrc). Keeps ~/.zshrc and the login shell as they are.
step "Oh My Zsh"
if [ ! -d "$HOME/.oh-my-zsh" ]; then
  sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc
else
  echo "already installed"
fi

# 5. Hammerspoon (Mac-only)
step "Hammerspoon config"
mkdir -p "$HOME/.hammerspoon/Spoons"
HS_SRC="$DOTFILES/mac/hammerspoon/init.lua"
HS_DEST="$HOME/.hammerspoon/init.lua"
if [ -L "$HS_DEST" ] && [ "$(readlink "$HS_DEST")" = "$HS_SRC" ]; then
  echo "init.lua already linked"
else
  if [ -e "$HS_DEST" ] && [ ! -L "$HS_DEST" ]; then
    BAK="$HS_DEST.bak-$(date +%Y%m%d-%H%M%S)"; mv "$HS_DEST" "$BAK" && echo "backed up old init.lua to $BAK"
  fi
  ln -sfn "$HS_SRC" "$HS_DEST" && echo "linked $HS_DEST -> $HS_SRC"
fi
[ -d "$HOME/.hammerspoon/Spoons/SpaceName.spoon" ] \
  || git clone https://github.com/ekalinin/SpaceName.git "$HOME/.hammerspoon/Spoons/SpaceName.spoon"

# 5b. macOS system settings (trackpad, etc)
step "macOS settings"
bash "$DOTFILES/mac/macos-defaults.sh"

# 6. 1Password as the SSH agent — GitHub keys live in 1Password, never on disk
step "1Password SSH agent"
# Skip anything already present, even if installed outside Homebrew
# (brew errors out if the app already exists in /Applications)
[ -d /Applications/1Password.app ] || brew install --cask 1password
command -v op >/dev/null 2>&1 || brew install --cask 1password-cli
OP_SOCK="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
if [ ! -S "$OP_SOCK" ]; then
  open -a 1Password
  echo "In the 1Password app:"
  echo "  1. Sign in."
  echo "  2. Settings → Developer → turn on 'Use the SSH agent'."
  echo "  3. Settings → Developer → turn on 'Integrate with 1Password CLI'."
  read -rp "Press Enter when done... " _ </dev/tty
fi
mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
if ! grep -q '2BUA8C4S2C.com.1password/t/agent.sock' "$HOME/.ssh/config" 2>/dev/null; then
  # Append, never prepend: an Include placed after a Host line only applies to that host
  printf '\nHost github.com\n  IdentityAgent "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"\n' >> "$HOME/.ssh/config"
  chmod 600 "$HOME/.ssh/config"
  echo "~/.ssh/config: github.com now uses the 1Password SSH agent"
fi

# 7. GitHub SSH — needed for the private examspark Homebrew tap
step "GitHub SSH access"
# `ssh -T` to GitHub always exits 1 (no shell access), even on success, so check
# its output instead of its exit code (a pipeline would fail under pipefail).
SSH_OUT=$(ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -T git@github.com 2>&1 || true)
if [[ "$SSH_OUT" == *"successfully authenticated"* ]]; then
  echo "ok"
  git -C "$DOTFILES" remote set-url origin "$REPO_SSH"   # so you can push changes
else
  echo "Not working. Check that your GitHub SSH key is saved in 1Password and the SSH agent is on."
  echo "Without it, the examspark tap and its tools will fail to install; everything else still works."
  ask "Continue anyway?" || exit 1
fi

# 8. Apps and command-line tools
step "Homebrew packages (mac/Brewfile)"
echo "App Store apps need you signed in to the App Store app first."
ask "Signed in and ready?" || { echo "Run this script again when ready."; exit 0; }
# Homebrew 7+ refuses to load formulae from non-official taps until you trust them.
# Trust every tap listed in the Brewfile.
TAPS=()
while IFS= read -r t; do TAPS+=("$t"); done < <(sed -nE 's/^tap "([^"]+)".*/\1/p' "$DOTFILES/mac/Brewfile")
if [ ${#TAPS[@]} -gt 0 ]; then brew trust --tap "${TAPS[@]}"; fi
brew bundle --file="$DOTFILES/mac/Brewfile" \
  || echo "Some items failed. Re-run: brew bundle --file=$DOTFILES/mac/Brewfile"

# 9. Node versions via nvm
step "Node (nvm)"
export NVM_DIR="$HOME/.nvm"; mkdir -p "$NVM_DIR"
set +u; . "$(brew --prefix nvm)/nvm.sh"
nvm install 20 && nvm install 22 && nvm install 24 && nvm alias default 24
# Global npm tools go into the default Node (24); nvm keeps globals per Node version.
nvm use default >/dev/null
command -v _awsp >/dev/null 2>&1 || npm install -g awsp   # AWS profile picker; `awsp` alias is in zsh/zshrc
set -u

# 10. Claude Code CLI
step "Claude Code"
command -v claude >/dev/null 2>&1 || curl -fsSL https://claude.ai/install.sh | bash

# 11. examspark team skills (private repo, installed as copies into ~/.claude/skills)
step "examspark team skills"
if ask "Install examspark team skills for Claude Code and Codex?"; then
  gh auth status >/dev/null 2>&1 || gh auth login </dev/tty
  npx -y skills@latest add examspark/skills --skill '*' -g -a claude-code -a codex -y \
    || echo "Failed. Retry later with: npx skills@latest add examspark/skills --skill '*' -g -a claude-code -a codex -y"
fi

step "Done"
echo "Still manual: see 'Manual steps' in $DOTFILES/README.md (Adobe apps, licenses, secrets)."
