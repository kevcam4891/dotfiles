#!/bin/bash
# macos-defaults.sh — macOS system settings (macOS ONLY).
# Run by bootstrap-mac.sh; safe to run on its own any time.
# Some settings only take effect after you log out and back in.
set -euo pipefail

if [ "$(uname -s)" != "Darwin" ]; then
  echo "macOS only."; exit 1
fi

# Built-in trackpad and Magic Trackpad keep separate copies of these settings
TRACKPADS=(com.apple.AppleMultitouchTrackpad com.apple.driver.AppleBluetoothMultitouch.trackpad)

# --- Trackpad: three-finger drag ---
# Same as Accessibility → Pointer Control → Trackpad Options → Dragging style: Three Finger Drag.
# Three-finger drag takes over three-finger swipes, so swipes between Spaces and
# Mission Control move to four fingers (what System Settings does automatically).
for d in "${TRACKPADS[@]}"; do
  defaults write "$d" TrackpadThreeFingerDrag -bool true
  defaults write "$d" TrackpadThreeFingerHorizSwipeGesture -int 0
  defaults write "$d" TrackpadThreeFingerVertSwipeGesture -int 0
  defaults write "$d" TrackpadFourFingerHorizSwipeGesture -int 2
  defaults write "$d" TrackpadFourFingerVertSwipeGesture -int 2
done
# System Settings keeps a per-Mac copy of the same choices; keep it in step.
defaults -currentHost write NSGlobalDomain com.apple.trackpad.threeFingerDragGesture -int 1
defaults -currentHost write NSGlobalDomain com.apple.trackpad.threeFingerHorizSwipeGesture -int 0
defaults -currentHost write NSGlobalDomain com.apple.trackpad.threeFingerVertSwipeGesture -int 0
defaults -currentHost write NSGlobalDomain com.apple.trackpad.fourFingerHorizSwipeGesture -int 2
defaults -currentHost write NSGlobalDomain com.apple.trackpad.fourFingerVertSwipeGesture -int 2

# --- Trackpad: four-finger swipe down = App Exposé (all windows of the current app) ---
# Same as System Settings → Trackpad → More Gestures → App Exposé. Off by default.
defaults write com.apple.dock showAppExposeGestureEnabled -bool true

# --- Spaces: keep them in a fixed order ---
# Same as System Settings → Desktop & Dock → Mission Control →
# "Automatically rearrange Spaces based on most recent use". On by default.
defaults write com.apple.dock mru-spaces -bool false

# The Dock owns the App Exposé and Spaces settings above; restart it to apply them.
killall Dock 2>/dev/null || true

# --- Trackpad: tap to click ---
for d in "${TRACKPADS[@]}"; do
  defaults write "$d" Clicking -bool true
done
defaults -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1
defaults write NSGlobalDomain com.apple.mouse.tapBehavior -int 1

# --- Scrolling: turn OFF natural scrolling ---
# Same as System Settings → Trackpad → Scroll & Zoom → Natural scrolling (also applies to mice)
defaults write NSGlobalDomain com.apple.swipescrolldirection -bool false

echo "macOS settings applied. Log out and back in for trackpad changes to take effect."
