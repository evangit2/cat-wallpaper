#!/bin/bash
# Install cat-wallpaper — everything non-technical is handled here:
# checking for Python 3 (and installing it if missing), downloading what
# it needs, setting up the daily schedule, and friendly errors.
#
#   Linux (incl. Omarchy):  ./install.sh            -> systemd user timer
#   macOS:                  ./install.sh            -> LaunchAgent (same script!)
#   Windows:                see install.ps1 (PowerShell)
#
# Super easy one-liners (downloads + installs as needed):
#   Linux/macOS:  curl -fsSL https://raw.githubusercontent.com/evangit2/cat-wallpaper/main/install.sh | bash
#   Windows (PowerShell): irm https://raw.githubusercontent.com/evangit2/cat-wallpaper/main/install.ps1 | iex
#
# ./install.sh --no-run   install only, don't set a cat yet
#
# Safe to re-run. No pip installs (Python 3 stdlib only). Sudo is only
# ever asked for if Python genuinely has to be installed as a package,
# and the script always tells you why before it does.
set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/evangit2/cat-wallpaper/main"
FAILED_STAGE="installing cat-wallpaper"

step() { printf '\n==> %s\n' "$*"; }
ok()   { printf '    %s\n' "$*"; }
warn() { printf '    %s\n' "$*" >&2; }

friendly_fail() {
  local msg="$1"
  printf '\nSomething went wrong while %s.\n' "$FAILED_STAGE" >&2
  printf '  %s\n' "$msg" >&2
  printf 'Nothing was changed that cannot be undone — just run the installer again:\n' >&2
  printf '  curl -fsSL %s/install.sh | bash\n' "$REPO_RAW" >&2
  printf 'If it keeps failing, please copy this message into a GitHub issue:\n' >&2
  printf '  https://github.com/evangit2/cat-wallpaper/issues\n' >&2
  exit 1
}

# Resolve the script's own directory when run from a checkout; when
# piped in via `curl | bash` there is no file, so fall back to $PWD.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || pwd)"
if [ ! -f "$SCRIPT_DIR/cat-wallpaper" ]; then
  SCRIPT_DIR="$PWD"
fi

OS="$(uname -s)"
case "$OS" in
  Darwin) STATE_DIR="$HOME/Library/Application Support/cat-wallpaper" ;;
  *)      STATE_DIR="$HOME/.local/share/cat-wallpaper" ;;
esac
BIN_DIR="$HOME/.local/bin"
mkdir -p "$STATE_DIR" || friendly_fail "could not create $STATE_DIR (permission problem?)."

NO_RUN=0
[ "${1:-}" = "--no-run" ] && NO_RUN=1

# ---------------------------------------------------------------- python --
have_python3() {
  # `command -v python3` alone is not enough: a broken shim can exist.
  # Require it to actually run and look like Python 3.
  command -v python3 >/dev/null 2>&1 || command -v python >/dev/null 2>&1 || return 1
  local py
  py="$(command -v python3 || command -v python)"
  "$py" -c 'import sys; assert sys.version_info >= (3, 8)' >/dev/null 2>&1
}

find_python() {
  have_python3 || return 1
  command -v python3 || command -v python
}

install_python_macos() {
  # 1) Xcode Command Line Tools (Apple's own installer; opens a dialog
  #    the first time and includes Python 3). Ask first, warn loudly.
  FAILED_STAGE="installing Python 3 (macOS)"
  if command -v xcode-select >/dev/null 2>&1; then
    echo
    warn "Python 3 was not found, so macOS needs its Command Line Tools"
    warn "(Apple's installer — a dialog will appear and may take a few minutes)."
    warn "If nothing appears, install it manually from https://developer.apple.com/download"
    warn "or https://www.python.org/downloads/macos/ , then re-run this installer."
    if xcode-select --install >/dev/null 2>&1; then
      echo "    Waiting for the Command Line Tools to finish..."
      # Poll (up to ~10 minutes) instead of assuming it is instant.
      local waited=0
      while [ "$waited" -lt 600 ]; do
        sleep 10; waited=$((waited + 10))
        if find_python >/dev/null 2>&1; then break; fi
      done
      find_python >/dev/null 2>&1 && return 0
      warn "Command Line Tools did not finish in time; continuing anyway..."
    else
      warn "xcode-select --install could not be started; trying Homebrew next..."
    fi
  fi
  # 2) Homebrew, if the user already has it.
  if command -v brew >/dev/null 2>&1; then
    step "Installing Python 3 with Homebrew (brew install python)..."
    brew install python >/dev/null 2>&1 || \
      friendly_fail "Homebrew could not install Python. Please install Python 3 from https://www.python.org/downloads/macos/ and re-run."
    hash -r
    find_python >/dev/null 2>&1 && return 0
  fi
  # 3) Last resort: the official python.org installer package. This
  #    needs admin (sudo) — say so plainly, then run it unattended-ish.
  echo
  warn "Python 3 is still missing. The last automated option is Apple's"
  warn "official Python installer from python.org, which needs your Mac password (sudo)."
  warn "It installs for all users and cannot be undone from here."
  warn "Press Ctrl+C now to cancel, or wait 10 seconds to continue..."
  sleep 10
  local pkg="$STATE_DIR/Python.pkg"
  step "Downloading the official Python installer..."
  curl -fsSL "https://www.python.org/ftp/python/3.13.9/python-3.13.9-macos11.pkg" -o "$pkg" \
    || friendly_fail "the Python installer download failed (check your internet connection and re-run)."
  step "Installing Python 3 (you will be asked for your password)..."
  sudo installer -pkg "$pkg" -target / \
    || friendly_fail "the Python installer failed (sudo installer error). Python 3 is available at https://www.python.org/downloads/macos/"
  rm -f "$pkg"
  hash -r
  find_python >/dev/null 2>&1 && return 0
  friendly_fail "Python still not found after installing. Please install it from https://www.python.org/downloads/macos/ and re-run."
}

install_python_linux() {
  FAILED_STAGE="installing Python 3 (Linux)"
  local pm=""
  if command -v apt-get >/dev/null 2>&1; then pm="apt-get"
  elif command -v dnf >/dev/null 2>&1; then pm="dnf"
  elif command -v pacman >/dev/null 2>&1; then pm="pacman"
  elif command -v zypper >/dev/null 2>&1; then pm="zypper"
  elif command -v apk >/dev/null 2>&1; then pm="apk"
  elif command -v xbps-install >/dev/null 2>&1; then pm="xbps"
  else
    friendly_fail "no supported package manager was found (looked for apt-get, dnf, pacman, zypper, apk, xbps). Please install Python 3 with your distro's package manager, then re-run."
  fi

  echo
  echo "    Python 3 was not found, so it will be installed with $pm."
  echo "    This needs your password (sudo). Press Ctrl+C now to cancel."
  case "$pm" in
    apt-get)
      sudo apt-get update -y >/dev/null 2>&1 || warn "apt-get update had problems; trying the install anyway..."
      sudo apt-get install -y python3 \
        || friendly_fail "apt-get could not install python3. Please install Python 3 manually (e.g. sudo apt-get install python3) and re-run."
      ;;
    dnf)
      sudo dnf install -y python3 \
        || friendly_fail "dnf could not install python3. Please install Python 3 manually (e.g. sudo dnf install python3) and re-run."
      ;;
    pacman)
      sudo pacman -Sy --noconfirm python \
        || friendly_fail "pacman could not install python. Please install Python manually (e.g. sudo pacman -S python) and re-run."
      ;;
    zypper)
      sudo zypper --non-interactive install python3 \
        || friendly_fail "zypper could not install python3. Please install Python 3 manually and re-run."
      ;;
    apk)
      sudo apk add --no-cache python3 \
        || friendly_fail "apk could not install python3. Please install Python 3 manually and re-run."
      ;;
    xbps)
      sudo xbps-install -Sy python3 \
        || friendly_fail "xbps-install could not install python3. Please install Python 3 manually and re-run."
      ;;
  esac
  hash -r
  find_python >/dev/null 2>&1 && return 0
  friendly_fail "Python still not found after installing with $pm. Please install Python 3 manually and re-run."
}

step "Checking for Python 3..."
PYTHON_BIN="$(find_python || true)"
if [ -z "${PYTHON_BIN:-}" ]; then
  if [ "$OS" = "Darwin" ]; then
    install_python_macos
  else
    install_python_linux
  fi
  PYTHON_BIN="$(find_python || true)"
fi
if [ -z "${PYTHON_BIN:-}" ] || ! "$PYTHON_BIN" -c 'import sys; assert sys.version_info >= (3, 8)' >/dev/null 2>&1; then
  friendly_fail "Python 3 (>= 3.8) is required but was not found or does not run correctly."
fi
ok "Found Python: $PYTHON_BIN"

# ------------------------------------------------------------ obtain tool --
FAILED_STAGE="downloading/installing cat-wallpaper"
step "Getting cat-wallpaper..."
if [ -f "$SCRIPT_DIR/cat-wallpaper" ]; then
  SRC="$SCRIPT_DIR/cat-wallpaper"
  ok "Using the copy next to this installer."
else
  SRC="$STATE_DIR/cat-wallpaper.downloaded"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$REPO_RAW/cat-wallpaper" -o "$SRC" \
      || friendly_fail "the download failed (check your internet connection and re-run). No curl? Install curl first: most distros include it; otherwise download $REPO_RAW/cat-wallpaper manually."
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$SRC" "$REPO_RAW/cat-wallpaper" \
      || friendly_fail "the download failed (check your internet connection and re-run)."
  else
    friendly_fail "neither curl nor wget was found, so the tool cannot be downloaded. Please install curl (e.g. sudo apt-get install curl) and re-run, or download $REPO_RAW/cat-wallpaper manually."
  fi
  chmod +x "$SRC" 2>/dev/null || true
  ok "Downloaded cat-wallpaper."
fi

mkdir -p "$BIN_DIR" || friendly_fail "could not create $BIN_DIR."

# ---------------------------------------------------------------- install --
FAILED_STAGE="setting up the daily schedule"
if [ "$OS" = "Darwin" ]; then
  # Native macOS: LaunchAgent installed by the tool itself (--install),
  # running with the interpreter we just verified.
  cp "$SRC" "$BIN_DIR/cat-wallpaper" || friendly_fail "could not copy the tool to $BIN_DIR."
  chmod +x "$BIN_DIR/cat-wallpaper" || true
  step "Setting up the daily schedule (LaunchAgent)..."
  INSTALL_ARGS="--install"
  [ "$NO_RUN" = "1" ] && INSTALL_ARGS="$INSTALL_ARGS --no-run"
  if ! "$PYTHON_BIN" "$BIN_DIR/cat-wallpaper" $INSTALL_ARGS; then
    friendly_fail "the macOS LaunchAgent could not be set up (see messages above; log: $STATE_DIR/cat-wallpaper.log)."
  fi
else
  # Linux (incl. Omarchy): systemd user timer. If systemd user services
  # are unavailable, fall back to a user crontab entry.
  mkdir -p "$HOME/.config/systemd/user"
  install -Dm755 "$SRC" "$BIN_DIR/cat-wallpaper" \
    || friendly_fail "could not install the tool to $BIN_DIR (permission problem?)."

  if command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
    step "Setting up the daily schedule (systemd timer)..."
    # Units ship in the repo; when piped via curl they may not exist
    # locally, so generate equivalent units inline.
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

    systemctl --user daemon-reload \
      || friendly_fail "systemctl --user daemon-reload failed. Your files are installed; try again once systemd user services work (see: systemctl --user status)."
    systemctl --user enable --now cat-wallpaper.timer \
      || friendly_fail "the daily timer could not be enabled. Files are installed; try: systemctl --user enable --now cat-wallpaper.timer"
    ok "Daily timer enabled."
  elif command -v crontab >/dev/null 2>&1; then
    step "systemd user services unavailable — using a cron fallback..."
    if ! (crontab -l 2>/dev/null | grep -v 'cat-wallpaper --daily'; \
          echo "0 9 * * * $BIN_DIR/cat-wallpaper --daily") | crontab -; then
      friendly_fail "the cron entry could not be installed. The tool is installed; add this yourself: 0 9 * * * $BIN_DIR/cat-wallpaper --daily"
    fi
    ok "Daily cron entry installed (09:00)."
  else
    friendly_fail "no systemd user service and no crontab were found, so the daily schedule cannot be set up. The tool is installed at $BIN_DIR/cat-wallpaper — run it manually any time for a new cat."
  fi
fi

# ------------------------------------------------------------ first cat --
if [ "$NO_RUN" != "1" ]; then
  FAILED_STAGE="fetching the first cat"
  step "Setting today's cat..."
  if ! "$BIN_DIR/cat-wallpaper"; then
    warn "The first cat could not be fetched just now (check your internet"
    warn "connection and run 'cat-wallpaper' later). The daily schedule is installed."
  fi
fi

printf '\nAll done!\n'
echo "  Every day at 9am (and after sign-in) you will get a new cat wallpaper."
echo "  Commands for later:"
echo "    cat-wallpaper            a brand-new cat, right now"
echo "    cat-wallpaper --status   what cat is showing today"
echo "    cat-wallpaper --stop     pause the daily cats (keep everything)"
echo "    cat-wallpaper --uninstall  remove the daily cats (add --purge to also delete downloaded cats)"
