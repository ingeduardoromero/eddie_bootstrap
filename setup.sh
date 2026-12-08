#!/usr/bin/env bash
# One-time Mac setup: installs Homebrew (if needed) and everything in the Brewfile.
# Usage: ./setup.sh
# Idempotent: checks first and skips everything already installed (CLI tools and apps),
# installs only what's missing (adopting apps already in /Applications), upgrades
# outdated apps (casks) from the Brewfile, and never upgrades CLI tools (formulae).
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

# 3. PowerShell moved from a cask to a formula; drop the old cask so `pwsh` doesn't clash
if brew list --cask powershell >/dev/null 2>&1; then
  echo "==> Replacing the old PowerShell cask with the formula…"
  brew uninstall --cask powershell
fi

# 3b. `agy update` swaps the antigravity-cli cask's symlink for a plain binary, which then
#     blocks the cask from (re)installing. Move such a stray binary aside so the cask can own it.
agy_bin="$(brew --prefix)/bin/agy"
if [[ -f "$agy_bin" && ! -L "$agy_bin" ]]; then
  echo "==> Moving a stray agy binary aside (to $agy_bin.bak) so Homebrew can manage it…"
  mv -f "$agy_bin" "$agy_bin.bak"
fi

# 4. Check first, then install only what's missing
#    --adopt:      take over apps already in /Applications instead of failing on them
#    --no-upgrade: an outdated tool counts as installed; never upgrade formulae here
brew update
bundle_status=0
echo "==> Checking CLI tools and apps against the Brewfile…"
if brew bundle check --file="$BREWFILE" --no-upgrade >/dev/null 2>&1; then
  echo "    Everything is already installed. Skipping install."
else
  echo "    Missing:"
  brew bundle check --file="$BREWFILE" --no-upgrade --verbose 2>/dev/null \
    | sed -n 's/^→ /      /p' || true
  echo "==> Installing only what's missing…"
  HOMEBREW_CASK_OPTS="${HOMEBREW_CASK_OPTS:-} --adopt" \
    brew bundle install --file="$BREWFILE" --no-upgrade || bundle_status=$?
fi

# 5. Update apps (casks) from the Brewfile that have a newer version.
#    Apps that update themselves (Chrome, Claude, Zoom…) are left to their own updaters.
echo "==> Checking apps for updates…"
casks=()
while IFS= read -r c; do [[ -n "$c" ]] && casks+=("$c"); done \
  < <(brew bundle list --file="$BREWFILE" --cask 2>/dev/null)
outdated=()
if (( ${#casks[@]} )); then
  while IFS= read -r c; do [[ -n "$c" ]] && outdated+=("$c"); done \
    < <(brew outdated --cask --quiet "${casks[@]}" 2>/dev/null || true)
fi
if (( ${#outdated[@]} )); then
  echo "    Updating: ${outdated[*]}"
  brew upgrade --cask "${outdated[@]}" || bundle_status=$?
else
  echo "    All apps are up to date."
fi

if [[ $bundle_status -ne 0 ]]; then
  echo
  echo "!! Some items failed (see the errors above). Fix them and re-run ./setup.sh"
fi

# 6. Things Homebrew can't install — only list the ones not found on this Mac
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

# 7. System extensions that need a one-time approval — only nag about the ones not enabled yet
needs_approval=()
if brew list --cask karabiner-elements >/dev/null 2>&1 \
   && ! systemextensionsctl list 2>/dev/null \
        | grep -q 'org.pqrs.Karabiner-DriverKit-VirtualHIDDevice.*\[activated enabled\]'; then
  needs_approval+=("Karabiner-Elements — open it and allow its driver in System Settings → General → Login Items & Extensions")
fi
# macFUSE's kext counts as approved once it's loaded, or built into the auxiliary kernel collection
# (where macOS puts approved third-party kexts on Apple silicon).
aux_kc=/Library/KernelCollections/AuxiliaryKernelExtensions.kc
if brew list --cask macfuse >/dev/null 2>&1 \
   && ! kmutil showloaded --list-only 2>/dev/null | grep -q 'io.macfuse' \
   && ! { [[ -r "$aux_kc" ]] && grep -q 'io.macfuse' "$aux_kc"; }; then
  needs_approval+=("macFUSE — allow its system extension in System Settings → Privacy & Security, then restart (on Apple silicon, first allow kernel extensions from Recovery → Startup Security Utility)")
fi
if (( ${#needs_approval[@]} )); then
  echo
  echo "==> Approve these system extensions:"
  printf '  • %s\n' "${needs_approval[@]}"
fi

exit "$bundle_status"
