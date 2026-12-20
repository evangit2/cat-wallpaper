# cat-wallpaper

A new random **high-res cat photo** as your desktop background, **every day** —
for **Linux (Omarchy/Hyprland), macOS, and Windows**, no API key, no account.

Photos come from [Pexels](https://www.pexels.com/) (free to use, professional
stock photos — not watermarked thumbnails). Each download is checked before
it's applied: landscape, at least 2560px wide if one is available (1920px
floor otherwise). Already-shown photos are remembered in a history file so
you don't get repeats.

![Screenshot](docs/screenshot.jpg)
*Screenshot wallpaper photo by [Jakub Zerdzicki](https://www.pexels.com/photo/27413592/) via Pexels ([Pexels License](https://www.pexels.com/license/)).*

## Install — one command per OS

**Linux (incl. Omarchy) / macOS**
```bash
curl -fsSL https://raw.githubusercontent.com/evangit2/cat-wallpaper/main/install.sh | bash
```
**Windows**
```powershell
irm https://raw.githubusercontent.com/evangit2/cat-wallpaper/main/install.ps1 | iex
```

Each installer handles everything for you: it checks for Python 3 and
installs it if missing (Windows `winget` → official python.org installer;
macOS Xcode Command Line Tools → Homebrew → python.org; Linux your distro's
package manager), downloads the tool when run as a one-liner, sets up the
daily schedule, and if anything fails it explains the exact fix in plain
language. No pip installs (Python stdlib only). Safe to re-run.

Prefer a checkout? `git clone` the repo, then `./install.sh` (Linux/macOS)
or `.\install.ps1` (Windows). Add `--no-run` / `-NoRun` to install without
setting today's cat yet.

## Stop / uninstall

```bash
cat-wallpaper --stop                     # pause daily cats (keeps everything)
cat-wallpaper --install                  # resume (macOS/Windows)
cat-wallpaper --uninstall                # remove the daily schedule + binary
cat-wallpaper --uninstall --purge        # ...and delete downloaded cats/history
```
Linux equivalents: `./install.sh` re-enables, `./uninstall.sh [--purge]`
removes. Windows: `.\install.ps1 -Stop` / `-Uninstall [-Purge]`.
Your *current* background image is always left in place — uninstalling only
stops future changes.

## Usage

```bash
cat-wallpaper              # new random cat, right now
cat-wallpaper --status     # show today's cat (id, dimensions, Pexels page)
cat-wallpaper --daily      # new cat only if none was set today (what the scheduler runs)
```

## How it works

- **Source:** `https://www.pexels.com/search/cat/` pages — a few random pages
  are scraped for photo IDs, shuffled, filtered to landscape via a small
  preview, then downloaded full-size from the Pexels CDN
  (`images.pexels.com`, requested at 3840px wide). If the live search is
  unreachable, a built-in pool of ~90 pre-verified landscape photo IDs is used.
- **No repeats:** used photo IDs accumulate in a per-OS state dir
  (`history.txt`): Linux `~/.local/share/cat-wallpaper/`, macOS
  `~/Library/Application Support/cat-wallpaper/`, Windows
  `%LOCALAPPDATA%\cat-wallpaper\` (images keep the newest 30, plus
  `current.json`).
- **Applied natively, per OS** (stdlib only, no extra packages):
  - Linux/Omarchy: `omarchy theme bg set`, falling back to repointing
    `~/.local/state/omarchy/current/background`.
  - macOS: `osascript` → System Events sets the picture on *every* desktop.
  - Windows: `SystemParametersInfoW` (`SPI_SETDESKWALLPAPER`) — persists
    across reboots and notifies running apps.
- **Schedule (daily 09:00 + once at login/boot, `--daily` dedupes to at
  most one new cat per day — whichever trigger fires first wins):**
  - Linux: `systemd/cat-wallpaper.timer` (`OnCalendar` 09:00,
    `OnStartupSec`/`OnActiveSec` 1min, `Persistent=true` so a missed day
    catches up at next login; no randomized delay).
  - macOS: LaunchAgent `com.evangit2.cat-wallpaper` (`StartCalendarInterval`
    09:00 + `RunAtLoad`, logs to `cat-wallpaper.log` in the state dir).
  - Windows: per-user Scheduled Task `cat-wallpaper` (daily 09:00 +
    logon trigger, `StartWhenAvailable` so a missed run fires at next logon).

## Change the time

- Linux: edit `OnCalendar=` in `~/.config/systemd/user/cat-wallpaper.timer`,
  then `systemctl --user daemon-reload && systemctl --user restart cat-wallpaper.timer`.
- macOS: edit `Hour`/`Minute` in
  `~/Library/LaunchAgents/com.evangit2.cat-wallpaper.plist`, then reload
  with `launchctl bootout gui/$(id -u) <plist> && launchctl bootstrap gui/$(id -u) <plist>`
  (or just re-run `./install.sh` after editing the defaults in the tool).
- Windows: Task Scheduler → `cat-wallpaper` → Properties → Trigger.

## Files

| Path | What |
| --- | --- |
| `cat-wallpaper` | The tool itself (single-file Python 3, stdlib only, all 3 OSes) |
| `install.sh` / `uninstall.sh` | Linux (systemd) + macOS (LaunchAgent) install/remove |
| `install.ps1` | Windows install/remove (Scheduled Task, per-user PATH) |
| `systemd/cat-wallpaper.{service,timer}` | Linux daily timer units |
| `docs/screenshot.jpg` | README screenshot (Jakub Zerdzicki via Pexels, credit above) |

State and downloaded images live in the per-OS data dir listed above.

## Requirements

- Python 3 (standard library only — nothing to pip install)
- Network access to Pexels
- Linux: Omarchy/Hyprland for the native setter (the file is still saved and
  the symlink fallback applies; other desktops aren't wired up yet)

Photos are Pexels content under the [Pexels License](https://www.pexels.com/license/).
