#!/bin/bash
# Remove cat-wallpaper on Linux/macOS.
#   ./uninstall.sh            remove scheduler + binary
#   ./uninstall.sh --purge    also delete downloaded cats/history
# To just pause (keep everything):  cat-wallpaper --stop
set -euo pipefail

case "$(uname -s)" in
  Darwin)
    # Delegate to the tool: bootout + delete the LaunchAgent plist.
    STATE_DIR="$HOME/Library/Application Support/cat-wallpaper"
    BIN="$HOME/.local/bin/cat-wallpaper"
    PY="$(command -v python3 || true)"
    if [ -x "$BIN" ] && [ -n "$PY" ]; then
      if [ "${1:-}" = "--purge" ]; then
        "$PY" "$BIN" --uninstall --purge
      else
        "$PY" "$BIN" --uninstall
      fi
    else
      PLIST="$HOME/Library/LaunchAgents/com.evangit2.cat-wallpaper.plist"
      launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null || \
        launchctl unload -w "$PLIST" 2>/dev/null || true
      rm -f "$PLIST"
      echo "Removed LaunchAgent: $PLIST"
    fi
    rm -f "$HOME/.local/bin/cat-wallpaper"
    if [ "${1:-}" = "--purge" ] && [ ! -x "$STATE_DIR/cat-wallpaper" ]; then
      rm -rf "$STATE_DIR" 2>/dev/null || true
    fi
    echo "cat-wallpaper removed (your current background image was left in place)."
    ;;
  *)
    systemctl --user disable --now cat-wallpaper.timer 2>/dev/null || true
    rm -f "$HOME/.config/systemd/user/cat-wallpaper.service" \
          "$HOME/.config/systemd/user/cat-wallpaper.timer" \
          "$HOME/.local/bin/cat-wallpaper"
    systemctl --user daemon-reload

    if [ "${1:-}" = "--purge" ]; then
      rm -rf "$HOME/.local/share/cat-wallpaper"
      echo "Purged ~/.local/share/cat-wallpaper"
    fi

    echo "cat-wallpaper removed (your current background image was left in place)."
    ;;
esac
