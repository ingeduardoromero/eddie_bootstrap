#!/usr/bin/env bash
# One-time Mac setup: installs Homebrew (if needed) and everything in the Brewfile.
# Usage: ./setup.sh
# Safe to re-run: installs only what's missing, adopts apps already in /Applications,
# never upgrades or uninstalls (except swapping the old PowerShell cask for the formula).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BREWFILE="$SCRIPT_DIR/Brewfile"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This script is for macOS only." >&2
  exit 1
fi

# 0. Ask for the admin password once, then keep sudo alive until the script ends,
#    so app installers don't prompt again and again.
echo "==> Admin password needed once for app installers:"
sudo -v
( while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) 2>/dev/null &
SUDO_KEEPALIVE_PID=$!
trap 'kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true' EXIT

# 1. Xcode Command Line Tools (needed by Homebrew)
if ! xcode-select -p >/dev/null 2>&1; then
  echo "==> Installing Xcode Command Line Tools…"
  xcode-select --install
  echo "Finish the installer window, then re-run ./setup.sh"
  exit 0
fi

# 2. Homebrew
if ! command -v brew >/dev/null 2>&1; then
  echo "==> Installing Homebrew…"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv)"

# 3. PowerShell moved from a cask to a formula; drop the old cask so `pwsh` doesn't clash
if brew list --cask powershell >/dev/null 2>&1; then
  echo "==> Replacing the old PowerShell cask with the formula…"
  brew uninstall --cask powershell
fi

# 4. Everything in the Brewfile
#    --adopt:      take over apps already in /Applications instead of failing on them
#    --no-upgrade: install what's missing, never upgrade what's already there
echo "==> Installing from Brewfile…"
brew update
bundle_status=0
HOMEBREW_CASK_OPTS="${HOMEBREW_CASK_OPTS:-} --adopt" \
  brew bundle --file="$BREWFILE" --no-upgrade || bundle_status=$?

if [[ $bundle_status -ne 0 ]]; then
  echo
  echo "!! Some items failed (see the errors above). Fix them and re-run ./setup.sh"
fi

# 5. Things Homebrew can't install — only list the ones not found on this Mac
has_app() {  # true if any of the given names exists in /Applications or ~/Applications
  local name
  for name in "$@"; do
    compgen -G "/Applications/$name" >/dev/null && return 0
    compgen -G "$HOME/Applications/$name" >/dev/null && return 0
    compgen -G "$HOME/Applications/Chrome Apps.localized/$name" >/dev/null && return 0
  done
  return 1
}

manual=()
has_app "Amazon Kindle.app" "Kindle.app" || manual+=("Amazon Kindle — Mac App Store")
has_app "Gemini.app"                      || manual+=("Gemini — the Google Gemini desktop app (no Homebrew cask)")
has_app "NTFS for Mac.app"                || manual+=("NTFS for Mac — from the vendor's site (license required)")
has_app "Smart Switch" "Smart Switch.app" || manual+=("Samsung Smart Switch — samsung.com/smart-switch")
has_app "Adobe Acrobat*"                  || manual+=("Adobe Acrobat — from the Creative Cloud app")
has_app "Adobe After Effects*"            || manual+=("Adobe After Effects — from the Creative Cloud app")
has_app "Google Docs.app"                 || manual+=("Google Docs — Chrome web app: open it in Chrome → ⋮ → Cast, save, and share → Install page as app")
has_app "Google Sheets.app"               || manual+=("Google Sheets — Chrome web app (same steps as Docs)")
has_app "Google Slides.app"               || manual+=("Google Slides — Chrome web app (same steps as Docs)")

echo
if (( ${#manual[@]} )); then
  echo "==> Install these by hand:"
  printf '  • %s\n' "${manual[@]}"
else
  echo "==> Nothing left to install by hand."
fi

echo
echo "macFUSE and Karabiner-Elements ask you to allow their system extensions in"
echo "System Settings → Privacy & Security the first time you open them."

exit "$bundle_status"
