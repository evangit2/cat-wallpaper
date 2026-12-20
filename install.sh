#!/bin/bash
# Install cat-wallpaper.
#
#   Linux (incl. Omarchy):  ./install.sh            -> systemd user timer
#   macOS:                  ./install.sh            -> LaunchAgent (same script!)
#   Windows:                see install.ps1 (PowerShell)
#
# Super easy one-liners (from the repo root; clones/downloads as needed):
#   Linux/macOS:  curl -fsSL https://raw.githubusercontent.com/evangit2/cat-wallpaper/main/install.sh | bash
#   macOS (same line works) or: ./install.sh
#   Windows (PowerShell): irm https://raw.githubusercontent.com/evangit2/cat-wallpaper/main/install.ps1 | iex
#
# ./install.sh --no-run   install only, don't set a cat yet
#
# The script is safe to re-run: it overwrites the old copy and re-enables
# the scheduler. No sudo, no pip installs (Python 3 stdlib only).
set -euo pipefail

# Resolve the script's own directory when run from a checkout; when
# piped in via `curl | bash` there is no file, so fall back to $PWD.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || pwd)"
if [ ! -f "$SCRIPT_DIR/cat-wallpaper" ]; then
  SCRIPT_DIR="$PWD"
fi

STATE_DIR=""
case "$(uname -s)" in
  Darwin) STATE_DIR="$HOME/Library/Application Support/cat-wallpaper" ;;
  *)      STATE_DIR="$HOME/.local/share/cat-wallpaper" ;;
esac
BIN_DIR="$HOME/.local/bin"
mkdir -p "$STATE_DIR"

# --- obtain cat-wallpaper (from this checkout, else download it) ---
if [ -f "$SCRIPT_DIR/cat-wallpaper" ]; then
  SRC="$SCRIPT_DIR/cat-wallpaper"
else
  REPO_RAW="https://raw.githubusercontent.com/evangit2/cat-wallpaper/main"
  SRC="$STATE_DIR/cat-wallpaper"
  echo "cat-wallpaper: downloading the tool..."
  curl -fsSL "$REPO_RAW/cat-wallpaper" -o "$SRC" || \
    wget -qO "$SRC" "$REPO_RAW/cat-wallpaper"
  chmod +x "$SRC"
fi

NO_RUN=0
[ "${1:-}" = "--no-run" ] && NO_RUN=1

case "$(uname -s)" in
  Darwin)
    # Native macOS: LaunchAgent installed by the tool itself (--install).
    PY="$(command -v python3 || true)"
    if [ -z "$PY" ]; then
      echo "cat-wallpaper: Python 3 not found." >&2
      echo "  Install it with: xcode-select --install" >&2
      echo "  (or from https://www.python.org/downloads/macos/)" >&2
      exit 1
    fi
    mkdir -p "$BIN_DIR"
    cp "$SRC" "$BIN_DIR/cat-wallpaper"
    chmod +x "$BIN_DIR/cat-wallpaper"
    # --print-python inside --install uses sys.executable at runtime;
    # run with the discovered interpreter so the LaunchAgent is stable.
    INSTALL_ARGS="--install"
    [ "$NO_RUN" = "1" ] && INSTALL_ARGS="$INSTALL_ARGS --no-run"
    "$PY" "$BIN_DIR/cat-wallpaper" $INSTALL_ARGS
    echo
    echo "Done. Manual commands:"
    echo "  cat-wallpaper            new random cat now"
    echo "  cat-wallpaper --status   show current cat"
    echo "  cat-wallpaper --stop     pause the daily schedule (keep cats)"
    echo "  cat-wallpaper --uninstall [--purge]   remove scheduler (and cats)"
    ;;
  Linux|*)
    mkdir -p "$BIN_DIR" "$HOME/.config/systemd/user"
    install -Dm755 "$SRC" "$BIN_DIR/cat-wallpaper"
    # systemd units ship in the repo; when piped via curl they may not
    # exist locally, so generate equivalent units inline.
    if [ -f "$SCRIPT_DIR/systemd/cat-wallpaper.service" ]; then
      install -Dm644 "$SCRIPT_DIR/systemd/cat-wallpaper.service" \
        "$HOME/.config/systemd/user/cat-wallpaper.service"
      install -Dm644 "$SCRIPT_DIR/systemd/cat-wallpaper.timer" \
        "$HOME/.config/systemd/user/cat-wallpaper.timer"
    else
      cat > "$HOME/.config/systemd/user/cat-wallpaper.service" <<'EOF'
[Unit]
Description=Daily random high-res cat wallpaper (Pexels)

[Service]
Type=oneshot
ExecStart=%h/.local/bin/cat-wallpaper --daily
Environment=PATH=%h/.local/bin:/usr/share/omarchy/bin:/usr/local/bin:/usr/bin:/bin
EOF
      cat > "$HOME/.config/systemd/user/cat-wallpaper.timer" <<'EOF'
[Unit]
Description=Run cat-wallpaper once a day

[Timer]
OnCalendar=*-*-* 09:00:00
OnStartupSec=1min
OnActiveSec=1min
Persistent=true
Unit=cat-wallpaper.service

[Install]
WantedBy=timers.target
EOF
    fi

    systemctl --user daemon-reload
    systemctl --user enable --now cat-wallpaper.timer

    echo "cat-wallpaper installed. Daily timer:"
    systemctl --user list-timers cat-wallpaper.timer --no-pager || true

    if [ "$NO_RUN" != "1" ]; then
      "$BIN_DIR/cat-wallpaper"
    fi

    echo
    echo "Done. Manual commands:"
    echo "  cat-wallpaper           new random cat now"
    echo "  cat-wallpaper --status  show current cat"
    echo "  cat-wallpaper --daily   new cat only if none set today (what the timer runs)"
    echo "  cat-wallpaper --stop    pause the daily schedule (re-enable: systemctl --user enable --now cat-wallpaper.timer)"
    ;;
esac
