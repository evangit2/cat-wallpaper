#!/bin/bash
# Remove cat-wallpaper. Pass --purge to also delete downloaded cats/history.
set -euo pipefail

systemctl --user disable --now cat-wallpaper.timer 2>/dev/null || true
rm -f "$HOME/.config/systemd/user/cat-wallpaper.service" \
      "$HOME/.config/systemd/user/cat-wallpaper.timer" \
      "$HOME/.local/bin/cat-wallpaper"
systemctl --user daemon-reload

if [[ ${1:-} == "--purge" ]]; then
  rm -rf "$HOME/.local/share/cat-wallpaper"
  echo "Purged ~/.local/share/cat-wallpaper"
fi

echo "cat-wallpaper removed (your current background image was left in place)."
