# cat-wallpaper

A new random **high-res cat photo** as your desktop background, **every day** —
built for [Omarchy](https://omarchy.org/) (Hyprland), no API key, no account.

Photos come from [Pexels](https://www.pexels.com/) (free to use, professional
stock photos — not watermarked thumbnails). Each download is checked before
it's applied: landscape, at least 2560px wide if one is available (1920px
floor otherwise). Already-shown photos are remembered in a history file so
you don't get repeats.

![Screenshot](docs/screenshot.jpg)
*Screenshot wallpaper photo by [Jakub Zerdzicki](https://www.pexels.com/photo/27413592/) via Pexels ([Pexels License](https://www.pexels.com/license/)).*

## Why a new project?

Existing projects get close but none does exactly this on Omarchy/Hyprland:

| Project | What it does | Why not enough |
| --- | --- | --- |
| [CyberSecByte/catwallpaper](https://github.com/CyberSecByte/catwallpaper) | Only cat-specific one; random cat wallpaper, cross-platform | Last pushed 2023. Scrapes `getwallpapers.com` over plain HTTP, no resolution/orientation checks, no daily timer. Linux setter only handles GNOME/Xfce/MATE/KDE — crashes on Hyprland. |
| [aensley/backdrop](https://github.com/aensley/backdrop) | Daily wallpaper + systemd timer, very polished | Sources are NASA/Bing/NatGeo/Wikimedia — no cats. No Hyprland/Omarchy backend. |
| [evtn/splashpaper](https://github.com/evtn/splashpaper) | Random Unsplash wallpaper (`--search cat`) | Unmaintained since 2022, foreground loop (`--interval`) instead of a daily timer, no Omarchy integration. |
| [linux-wallpaper-rotator](https://github.com/b1ack0p/linux-wallpaper-rotator) / generic rotators | Rotates images on a timer | Only rotates photos you already have locally; downloads nothing. |

So this is the small missing piece: Pexels → verified high-res landscape cat →
`omarchy theme bg set`, once a day via a systemd user timer.

## Install

```bash
cd ~/Work/cat-wallpaper
./install.sh            # installs + enables the daily timer + sets today's cat
# or: ./install.sh --no-run   # install only, don't set a cat yet
```

## Usage

```bash
cat-wallpaper              # new random cat, right now
cat-wallpaper --status     # show today's cat (id, dimensions, Pexels page)
cat-wallpaper --daily      # new cat only if none was set today (what the timer runs)
```

## How it works

- **Source:** `https://www.pexels.com/search/cat/` pages — a few random pages
  are scraped for photo IDs, shuffled, filtered to landscape via a small
  preview, then downloaded full-size from the Pexels CDN
  (`images.pexels.com`, requested at 3840px wide). If the live search is
  unreachable, a built-in pool of ~90 pre-verified landscape photo IDs is used.
- **No repeats:** used photo IDs accumulate in
  `~/.local/share/cat-wallpaper/history.txt`.
- **Applied with:** `omarchy theme bg set <file>` (the supported Omarchy way),
  falling back to repointing `~/.local/state/omarchy/current/background`.
- **Schedule:** `systemd/cat-wallpaper.timer` — daily at 09:00, plus within
  1 minute of login/startup (`OnActiveSec=1min` / `OnStartupSec=1min`) with
  `Persistent=true`, so if the machine was off/asleep over the 09:00 elapse,
  today's cat is fetched at next login instead of waiting. No randomized
  delay: that previously pushed a past-due catch-up up to 2h after boot.
  `--daily` ensures at most one new cat per day, so whichever trigger fires
  first wins and the others are no-ops.

## Files

| Path | What |
| --- | --- |
| `cat-wallpaper` | The tool itself (single-file Python 3, stdlib only) |
| `install.sh` / `uninstall.sh` | Install to `~/.local/bin` + systemd user units; `--purge` on uninstall also removes downloaded cats |
| `systemd/cat-wallpaper.{service,timer}` | The daily timer |
| `docs/screenshot.jpg` | README screenshot (wallpaper by Jakub Zerdzicki via Pexels, see credit above) |

State and downloaded images live in `~/.local/share/cat-wallpaper/`
(`images/` keeps the newest 30, plus `history.txt` and `current.json`).

## Change the time

Edit `OnCalendar=` in `~/.config/systemd/user/cat-wallpaper.timer`
(e.g. `*-*-* 18:30:00`), then:

```bash
systemctl --user daemon-reload
systemctl --user restart cat-wallpaper.timer
```

## Requirements

- Omarchy (uses `omarchy theme bg set`)
- Python 3 (standard library only — nothing to pip install)
- Network access to Pexels

Photos are Pexels content under the [Pexels License](https://www.pexels.com/license/).
