#!/bin/bash
# Install cat-wallpaper: binary to ~/.local/bin, systemd user timer,
# and (unless --no-run) set the first cat right away.
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

install -Dm755 "$SRC_DIR/cat-wallpaper" "$HOME/.local/bin/cat-wallpaper"
install -Dm644 "$SRC_DIR/systemd/cat-wallpaper.service" "$HOME/.config/systemd/user/cat-wallpaper.service"
install -Dm644 "$SRC_DIR/systemd/cat-wallpaper.timer" "$HOME/.config/systemd/user/cat-wallpaper.timer"

systemctl --user daemon-reload
systemctl --user enable --now cat-wallpaper.timer

echo "cat-wallpaper installed. Daily timer:"
systemctl --user list-timers cat-wallpaper.timer --no-pager || true

if [[ ${1:-} != "--no-run" ]]; then
  "$HOME/.local/bin/cat-wallpaper"
fi

echo
echo "Done. Manual commands:"
echo "  cat-wallpaper           new random cat now"
echo "  cat-wallpaper --status  show current cat"
echo "  cat-wallpaper --daily   new cat only if none set today (what the timer runs)"
