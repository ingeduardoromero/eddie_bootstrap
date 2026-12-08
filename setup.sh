#!/usr/bin/env bash
# One-time Mac setup: installs Homebrew (if needed) and everything in the Brewfile.
# Usage: ./setup.sh        (safe to re-run; already-installed items are skipped)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BREWFILE="$SCRIPT_DIR/Brewfile"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This script is for macOS only." >&2
  exit 1
fi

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

# 3. Everything in the Brewfile
echo "==> Installing from Brewfile…"
brew update
brew bundle --file="$BREWFILE"

# 4. Things Homebrew can't install
cat <<'EOF'

==> Done. Install these by hand:
  • Amazon Kindle        — Mac App Store
  • Gemini               — the Google Gemini desktop app (no Homebrew cask)
  • NTFS for Mac         — from the vendor's site (license required)
  • Samsung Smart Switch — samsung.com/smart-switch
  • Adobe Acrobat, After Effects — from the Creative Cloud app
  • Google Docs / Sheets / Slides — Chrome web apps: open each in Chrome → ⋮ → Cast, save, and share → Install page as app

macFUSE and Karabiner-Elements ask you to allow their system extensions in
System Settings → Privacy & Security the first time you open them.
EOF
