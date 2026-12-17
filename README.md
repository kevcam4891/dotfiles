# dotfiles

My shell, git, editor and Mac setup.

## Layout

| Path | What it's for | Where it runs |
|---|---|---|
| `install.sh` | Links shared config into `$HOME`: zsh and git. Safe to re-run. | Any machine (Mac or Linux) |
| `zsh/zshrc` | Shared shell config: Oh My Zsh (if installed), aliases, functions, nvm/bun/pnpm/conda setup. Sourced from `~/.zshrc`. | Any machine |
| `git/gitconfig` | Shared git settings. Linked to `~/.gitconfig`. | Any machine |
| `git/gitignore_global` | Files git always ignores (`.DS_Store`, etc). | Any machine |
| `mac/bootstrap-mac.sh` | **Fresh Mac setup**: Apple dev tools, Homebrew, clones this repo, runs `install.sh`, Oh My Zsh, Hammerspoon, apps, Node, global npm tools (`awsp`), Claude Code, examspark team skills. Refuses to run on non-Macs. | macOS only |
| `mac/macos-defaults.sh` | macOS system settings: three-finger drag, four-finger swipe down for App Exposé, Spaces kept in a fixed order, tap to click, natural scrolling off. Add more `defaults write` lines here. | macOS only |
| `mac/Brewfile` | Every app and CLI tool to install with Homebrew, plus App Store apps. | macOS only |
| `mac/hammerspoon/init.lua` | Hotkeys and command palette. Linked to `~/.hammerspoon/init.lua`. | macOS only |

## New Mac

1. Make sure your GitHub SSH key is saved in 1Password (the setup script turns on 1Password's SSH agent; no key files to copy).
2. Sign in to the App Store app.
3. Run:

       curl -fsSL https://raw.githubusercontent.com/kevcam4891/dotfiles/main/mac/bootstrap-mac.sh | bash

   (On a totally fresh Mac it'll stop once to install Apple's command line tools; just run it again afterwards.)

## Linux server / other machine

    git clone https://github.com/kevcam4891/dotfiles.git ~/dotfiles
    ~/dotfiles/install.sh

## What is NOT in this repo (it's public)

These stay local on each machine and must be recreated by hand:

- `~/.zshrc`: machine-specific aliases, **tokens and secrets**. It ends with `source ~/dotfiles/zsh/zshrc`.
- `~/.gitconfig.local`: git name/email and GUI tool settings (Sourcetree, etc).
- `~/.ssh/`, `~/.aws/`: keys and credentials.

## Manual steps on a new Mac

| Item | How |
|---|---|
| Adobe Photoshop / Illustrator | Install from the Creative Cloud app |
| Graphite desktop app | graphite.dev (the `gt` CLI comes from the Brewfile) |
| Logi Bolt | logitech.com |
| espressoFlow | espres.so |
| Moises | moises.ai |
| ShortcutDetective | irradiatedsoftware.com |
| iTerm2 settings | Settings → General → Settings → load from a custom folder |
| Licenses / sign-ins | 1Password, Bartender, iStat Menus, CleanShot X, Pastebot, Tower, Sublime Text, ScreenFlow, Sketch |

## Keeping the Brewfile current

    brew bundle cleanup --file=~/dotfiles/mac/Brewfile   # lists installed things missing from the Brewfile
    brew bundle check --verbose --file=~/dotfiles/mac/Brewfile   # lists Brewfile items not installed
