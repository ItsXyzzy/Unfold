<div align="center">

<a href="https://itsxyzzy.github.io/Unfold/"><picture><source media="(prefers-color-scheme: dark)" srcset="guide/images/logo-dark.svg"><img src="guide/images/logo-light.svg" alt="unfold" width="420"></picture></a>

**A square, colourful bar for Hyprland, built on Quickshell.**<br>
Everything opens out of the tile it belongs to.

[Website](https://itsxyzzy.github.io/Unfold/) &nbsp;&nbsp; [Install](#install) &nbsp;&nbsp; [Guide](#guide) &nbsp;&nbsp; [Discord](https://discord.gg/7WtEFXFMpz)

<img src="guide/images/tour.webp" alt="The launcher, a timer crumbling off the bar, the wallpaper and its colours changing, and the bar settings" width="100%">

</div>

## Install

You need [Hyprland](https://hypr.land), and [Quickshell](https://quickshell.org) 0.3 or newer. On Arch, that's `sudo pacman -S quickshell`.

```sh
git clone https://github.com/ItsXyzzy/Unfold ~/unfold
```

**To try it**, just run it. Ctrl+C stops it.

```sh
qs -p ~/unfold
```

It runs beside the bar you already have, but covers your wallpaper with its own until you stop it.

**To keep it**, run the setup script:

```sh
~/unfold/setup
```

It asks before each thing it does:

- Installs any extra packages you want. This part's only for Arch and anything based on it
- Starts unfold with Hyprland, and gives it any keys you aren't already using
- Matches kitty, fish, fastfetch, Thunar and Spotify, if you have them

To take it all out again, run `~/unfold/setup undo`. To update, run `git -C ~/unfold pull`, then log out and back in. If you'd rather do it by hand, follow [the setup guide](guide/setup.md).

Then type `!wallpaper` in the launcher to pick one of the four it comes with. They all have a moving version, and you can add your own to the `Wallpaper` folder.

> [!IMPORTANT]
> The lock screen is on from the start. Before you use it, [try the practice lock](guide/lock-screen.md), which opens by itself after 30 seconds.

## What it does

| <img src="guide/images/focus.webp" alt="A focus session, with white tiles"> | <img src="guide/images/music.webp" alt="Music with lyrics and an equalizer, with black tiles"> |
|:---:|:---:|
| **Clock**<br>Calendar, timer, focus sessions, stopwatch, world clocks and countdowns | **Music**<br>Lyrics, live bars and an equalizer you can draw on |
| <img src="guide/images/settings.webp" alt="The settings, opened in the launcher"> | <img src="guide/images/lock.webp" alt="The lock screen"> |
| **Settings**<br>Smoke, glass, black or white, with numbers, dots or kanji | **Lock screen**<br>Your day at a glance, with fingerprint support |

There's also:

- **Launcher** for apps, sums, shell commands and clipboard history
- **Notes** you can type straight into, kept as Markdown files
- **An overview** of every workspace, with live windows you can drag around
- **Weather**, performance, volume, brightness, Wi-Fi, Bluetooth and battery
- **Notifications**, tray apps and a password prompt
- **Screenshots** and screen recording
- **Live wallpapers**, and colours picked from whichever one is up
- **Looks you can share** as a code, like `glass-strip-dots-night`
- **A wallpaper for the time of day**, with colours to match
- **Matching looks** for kitty, fish, fastfetch, Discord, Thunar, Zen, Spotify and your window borders

## Getting around

Hover a tile to open it. Click it for the obvious thing, like mute or pause. Scrolling usually works too.

Type these in the launcher. The first letter or two is enough:

| Type | To |
|---|---|
| `!settings` | Change how the bar looks and behaves |
| `!overview` | See every workspace at once |
| `!wallpaper` | Change the wallpaper and the colours |
| `!timer 10` | Start a timer. `90s` and `1h30` work too |
| `!note buy milk` | Keep a note |
| `!clipboard` | Everything you've copied |
| `!screenshot` `!record` | Capture the screen |
| `12*4` | Do a sum |
| `> firefox` | Run a command |

## Guide

- **[Setup](guide/setup.md)**: starting it, keys, optional packages, and what goes online
- **[Using it](guide/using.md)**: every tile, and what you can click, scroll and drag
- **[Lock screen](guide/lock-screen.md)**: trying it safely, and getting back in if it breaks
- **[Matching looks](guide/looks.md)**: window borders, kitty, fish, fastfetch, Discord, Thunar, Zen and Spotify
- **[How it's built](guide/files.md)**: what each file does

unfold is new, and it's only been used on a couple of machines so far, on CachyOS and NixOS. If something's off on yours, [open an issue](https://github.com/ItsXyzzy/Unfold/issues).

## Thanks to

[Quickshell](https://quickshell.org), [Open-Meteo](https://open-meteo.com) for the forecast, [lrclib](https://lrclib.net) for lyrics, [Simple Icons](https://simpleicons.org) for most of the [app logos](logos/README.md), [Nager.Date](https://date.nager.at) for holidays, and [system24](https://github.com/refact0r/system24) and [midnight](https://github.com/refact0r/midnight-discord), which the Discord theme is built on.

[GildedSeraphim](https://github.com/GildedSeraphim) added support for special workspaces, and tested it all on NixOS.

## Licence

unfold is under the [GPL-3.0](LICENSE). Use it and change it however you like. If you share your version, share its code under the same licence.

The fonts are under the SIL Open Font License. Each licence is in [`fonts/`](fonts).
