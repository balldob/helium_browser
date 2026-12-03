# Helium

A private, good-looking web browser built on the Firefox engine.

![Helium's start page](docs/screenshot.png)

Helium is **official Firefox ESR** with a Helium layer on top: its own start page, theme, icon,
privacy defaults and a separate profile. It downloads Firefox from Mozilla when you first run it,
so you always get Mozilla's signed builds and security updates.

## Quick start (Linux and macOS)

```sh
git clone https://github.com/balldob/helium_browser.git
cd helium_browser
./helium
```

The first run downloads the engine (about 85 MB), then opens Helium. On Linux,
`./helium --install-desktop` adds Helium to your app menu.

Requirements: `bash` and `curl`. On first launch Firefox shows its one-time Terms of Use notice,
because the engine is Mozilla's software.

## Quick start (Windows 10 and 11)

In PowerShell or Command Prompt:

```powershell
git clone https://github.com/balldob/helium_browser.git
cd helium_browser
.\helium.cmd
```

The first run downloads the engine (about 90 MB), then opens Helium. To add Helium to the Start
menu and desktop, run:

```powershell
.\helium.cmd --install-shortcut
```

No admin rights or installer are needed. Helium checks that the download is signed by Mozilla,
cuts the 7-Zip archive out of Mozilla's installer and unpacks it with Windows' built-in `tar.exe`
(or 7-Zip if you have it), giving a portable copy in `%LOCALAPPDATA%\Helium`. Windows, macOS and
Linux take the same options (on Windows, write `.\helium.cmd` instead of `./helium`).

If the automatic download doesn't work, download the Firefox installer yourself from
[mozilla.org](https://www.mozilla.org/firefox/all/#product-desktop-esr) and point Helium at it:

```powershell
.\helium.cmd --installer "$HOME\Downloads\Firefox Setup 153.8.0esr.exe"
```

It's checked the same way: it must be signed by Mozilla or match Mozilla's published checksums.

## What Helium changes

| Area | Helium |
| --- | --- |
| Start page | Helium page for new tabs and Home: your own shortcuts, a greeting, a choice of search engine and five accent colours named after noble gases (⚙ in the corner) |
| Look | Dark theme with a helium-glow accent, rounded tabs, pill address bar, Helium icon and window title |
| Search | DuckDuckGo by default (change it in Settings → Search) |
| Tracking | Strict tracking protection: trackers, cryptominers, fingerprinters, email trackers; third-party cookies partitioned |
| Connections | HTTPS-only mode, Global Privacy Control, no network prediction |
| Telemetry | Telemetry, studies, Pocket, sponsored tiles and suggestions turned off |
| Ad blocking | uBlock Origin installed from addons.mozilla.org on first run |
| Profile | Separate from any Firefox you already use; restores your last session |

Most of these are defaults you can still change in Helium's Settings.

## Commands

```
./helium [URL...]           open Helium (URLs open in tabs)
./helium --private          open a private window
./helium --update           download the latest Firefox ESR and re-apply Helium
./helium --where            show where the engine and profile live
./helium --reset-profile    start over with a fresh profile
./helium --uninstall        remove the engine and profile
./helium --help             all options
```

Environment variables: `HELIUM_HOME` (data folder), `HELIUM_PROFILE`, `HELIUM_LANG` (e.g. `de`,
`fr`, `pt-BR`) and `HELIUM_FIREFOX_PRODUCT` (`firefox-latest-ssl` for the regular release
channel instead of ESR).

## How it works

```
helium                         launcher for Linux and macOS: downloads Firefox, applies the layer, starts it
helium.cmd, helium.ps1         the same launcher for Windows
runtime/                       copied into the Firefox install on every launch
  helium.cfg                   autoconfig: new-tab page, theme, window title, default prefs
  defaults/pref/autoconfig.js  tells Firefox to load helium.cfg
  distribution/policies.json   enterprise policies: privacy, search engine, bookmarks, uBlock Origin
  helium/                      start page, theme stylesheet, logo
assets/                        icons and the Linux desktop entry
```

Data lives in `~/.local/share/helium` on Linux, `~/Library/Application Support/Helium` on
macOS and `%LOCALAPPDATA%\Helium` on Windows. Firefox keeps updating itself in place, and Helium's layer is re-applied each launch.

To customize further, edit the files in `runtime/` and restart Helium. You can also add your own
`userChrome.css` to the profile's `chrome/` folder, as in Firefox.

## Notes

- Tested on Linux x86-64 with Firefox 153 ESR. The Windows launcher's unpacking method was
  tested against Mozilla's Windows installer, but the script itself hasn't been run on Windows
  yet. The macOS path (download the `.dmg`, ad-hoc re-sign the modified app) hasn't been tested
  on a Mac yet.
- On Windows, the Start-menu shortcut starts the engine directly, so after editing `runtime/`,
  run `helium.cmd` once to re-apply the changes. The window and taskbar may still show the
  Firefox icon, since that comes from Mozilla's signed `firefox.exe`.
- Some built-in Firefox pages (the private-browsing page, About dialog, error pages) still say
  Firefox, because their text ships inside Mozilla's signed build.
- Helium isn't affiliated with or endorsed by Mozilla. Firefox is a trademark of the Mozilla
  Foundation. Helium doesn't redistribute Firefox; it downloads it from Mozilla on your machine.

## License

Helium's own files are MIT licensed (see `LICENSE`). Firefox is licensed under the MPL 2.0.
