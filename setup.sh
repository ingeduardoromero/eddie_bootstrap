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

# 5. Things Homebrew can't install (always printed)
cat <<'EOF'

==> Install these by hand:
  • Amazon Kindle        — Mac App Store
  • Gemini               — the Google Gemini desktop app (no Homebrew cask)
  • NTFS for Mac         — from the vendor's site (license required)
  • Samsung Smart Switch — samsung.com/smart-switch
  • Adobe Acrobat, After Effects — from the Creative Cloud app
  • Google Docs / Sheets / Slides — Chrome web apps: open each in Chrome → ⋮ → Cast, save, and share → Install page as app

macFUSE and Karabiner-Elements ask you to allow their system extensions in
System Settings → Privacy & Security the first time you open them.
EOF

exit "$bundle_status"
