#!/bin/zsh
# Builds Bonmot from source, installs it in ~/Applications and starts it.
# On first launch Bonmot adds its shortcuts (System Settings → Keyboard →
# Keyboard Shortcuts → Services → Text) and turns on "Open at Login".
#   ./install.sh              install / update
#   ./install.sh --uninstall  remove the app and its shortcuts
set -e
cd "${0:A:h}"
DEST="$HOME/Applications/Bonmot.app"

if [[ "$1" == "--uninstall" ]]; then
  pkill -x Bonmot 2>/dev/null || true
  [[ -x "$DEST/Contents/MacOS/Bonmot" ]] && "$DEST/Contents/MacOS/Bonmot" --uninstall
  rm -rf "$DEST"
  echo "Bonmot removed. Your settings are kept in ~/.config/bonmot (delete it to remove them too)."
  exit 0
fi

./build.sh
pkill -x Bonmot 2>/dev/null || true
mkdir -p "$HOME/Applications"
rm -rf "$DEST" && cp -R build/Bonmot.app "$DEST"

# Clean up the pre-release prototype ("AI Rephrase"), if present
if [[ -d "$HOME/Applications/AI Rephrase.app" || -d "$HOME/.config/ai-rephrase" ]]; then
  pkill -x AIRephrase 2>/dev/null || true
  rm -rf "$HOME/Applications/AI Rephrase.app"
  for n in "Rephrase in Claude" "Rephrase in ChatGPT" "Rephrase in place (AI)" "Translate in place (AI)" \
           "Rephrase with AI" "Rephrase with AI (copy)"; do
    rm -rf "$HOME/Library/Services/$n.workflow"
  done
  if [[ -d "$HOME/.config/ai-rephrase" && ! -d "$HOME/.config/bonmot" ]]; then
    mv "$HOME/.config/ai-rephrase" "$HOME/.config/bonmot"
  fi
fi

open "$DEST"
echo "Installed $DEST: look for the little robot in your menu bar."
