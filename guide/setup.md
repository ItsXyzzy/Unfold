# Setup

[Back to the front page](../README.md)

- [The setup script](#the-setup-script)
- [Start it with Hyprland](#start-it-with-hyprland)
- [Keys](#keys)
- [Optional packages](#optional-packages)
- [Hyprland extras](#hyprland-extras)
- [Settings in Theme.qml](#settings-in-themeqml)
- [Using it beside another shell](#using-it-beside-another-shell)
- [What goes online](#what-goes-online)

## The setup script

This does most of what's on this page, asking before each thing. Everything here assumes unfold's in `~/unfold`, so change that if yours is somewhere else.

```sh
~/unfold/setup
```

- It adds one line to your Hyprland config, for a file of its own called `unfold.lua`, or `unfold.conf` in an older setup. The older one gets it starting and the keys, but not the [extras](#hyprland-extras).
- It only takes keys you aren't using. If one's taken, it picks another and tells you.
- If Hyprland doesn't like what it added, it takes it straight back out.
- If you already start unfold yourself, it leaves your Hyprland config alone.
- It copies anything it changes first, with `.before-unfold` on the end.

If you move the folder, run it again from the new place. Your settings start over when you do, because Quickshell keeps them by path. `~/unfold/setup undo` puts it all back, apart from packages.

On NixOS your config can't be changed from a script, so it'll tell you what's missing and you can add the rest from here.

The rest of this page is how to do it by hand.

## Start it with Hyprland

In a Lua config:

```lua
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP; qs -p ~/unfold")
end)
```

In an older one:

```ini
exec-once = dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP; qs -p ~/unfold
```

The first part tells everything that starts later which screen it's on. Without it, unfold and other apps can take minutes to open on a fresh Hyprland.

## Keys

To open the launcher by tapping Super, take any other launcher off that key, then add this. In a Lua config:

```lua
hl.bind("SUPER + code:133", hl.dsp.exec_cmd("qs -p ~/unfold ipc call launcher toggle"), { release = true })
```

In an older one:

```ini
bindr = SUPER, SUPER_L, exec, qs -p ~/unfold ipc call launcher toggle
```

For the [overview](using.md#overview) on Super and Tab:

```lua
hl.bind("SUPER + Tab", hl.dsp.exec_cmd("qs -p ~/unfold ipc call overview toggle"))
```

Anything else can have a key too. Each of these goes after `qs -p ~/unfold ipc call`:

| Command | What it does |
|---|---|
| `launcher toggle` | Open the launcher |
| `launcher clipboard` | Go straight to what you've copied |
| `launcher settings` | Go straight to the settings |
| `launcher looks` | Go straight to the looks you've saved |
| `look wear glass-dots-night` | Put a look on by its code |
| `clock open timer` | Open the clock. Also takes `calendar`, `focus`, `stopwatch`, `world` and `soon` |
| `clock timer 10` | Start a 10 minute timer |
| `clock focus` | Start focusing, or pause it |
| `clock pause` | Pause or carry on with whatever the clock's showing |
| `overview toggle` | See every workspace at once |
| `notes open` | Open your notes, ready to type |
| `notes add "buy milk"` | Keep a note |
| `capture picture` | Take a screenshot |
| `capture video` | Record the screen. Again to stop |
| `wallpaper next` | Change the wallpaper. Also takes `previous` |
| `lock lock` | Lock the screen |
| `lock practice` | Lock it for 30 seconds, to [try it safely](lock-screen.md) |

## Optional packages

unfold works without any of these. Each one switches something on.

| For | Install |
|---|---|
| Clipboard history | `cliphist` `wl-clipboard` |
| Screenshots | `grim` `wl-clipboard` |
| Screen recording | `gpu-screen-recorder` |
| Live wallpapers | `ffmpeg` `qt6-multimedia` `qt6-multimedia-ffmpeg` |
| Battery | `upower` |
| Brightness | `brightnessctl` |
| Power modes | `power-profiles-daemon` |
| Music bars | `cava` |
| Equalizer | `easyeffects`, 8.2.8 or newer |
| Fingerprints | `fprintd` |
| Locking when you're away | `hypridle` |
| Messages when a timer ends | `libnotify` |
| The sound when a timer ends | `sound-theme-freedesktop` |
| App icons in colour | `papirus-icon-theme` |
| Kanji on the workspaces | `noto-fonts-cjk` |

To use other colour icons, change `IconTheme` at the top of `shell.qml`. To add a black one, see [logos](../logos/README.md#adding-one).

## Hyprland extras

Square corners, a 3px border and 8px gaps match the bar. For borders in each workspace's colour, see [Matching looks](looks.md#window-borders).

Glass tiles are easier to read with a blur behind them. In a Lua config:

```lua
local ok, saved = pcall(dofile, os.getenv("HOME") .. "/.local/state/unfold/borders.lua")
hl.layer_rule({
    name = "unfold-glass",
    match = { namespace = "^unfold-(bar|levels)$" },
    blur = ok and saved.glass == true,
    ignore_alpha = 0.1,
})
```

Taking a screenshot and the overview both start from exactly what's on your screen. This stops Hyprland animating them as well:

```lua
hl.layer_rule({
    name = "unfold-capture",
    match = { namespace = "^unfold-(capture|overview)$" },
    no_anim = true,
})
```

## Settings in Theme.qml

Most things are in `!settings`. These few are in `core/Theme.qml`:

| Name | What it does |
|---|---|
| `me` | Your name on the lock screen. It's your login name unless you put another here, or start unfold with `UNFOLD_NAME=Sam` in front |
| `place` | A town for the weather, like `"Dublin"`. Empty guesses from your internet address |
| `wallpapers` | The folder your wallpapers are in |
| `notes` | The folder your notes are in, like `"/home/sam/Notes"`. Empty is `Documents/Notes` |
| `ticker` | `false` stops tiles changing by themselves |
| `lyrics` | `false` stops looking lyrics up |
| `lock` | `false` leaves locking to another shell |
| `notifications` | `false` leaves notifications to another shell |

Saving any file reloads the bar.

Two things to try from a terminal:

```sh
# Every animation at a fifth of the speed
UNFOLD_SLOW=1 qs -p ~/unfold

# Another font: barlow, chivo, archivo, schibsted, saira or chakra
UNFOLD_FONT=saira qs -p ~/unfold
```

## Using it beside another shell

Only one shell can receive notifications at a time. If another one's running, unfold waits for it to quit. To leave them to the other one:

```sh
UNFOLD_NOTIFY=0 qs -p ~/unfold
```

The password prompt is the same. It needs Quickshell built with Polkit support, and nothing else doing that job, like `polkit-gnome` or `hyprpolkitagent`.

## What goes online

| Where | What it's sent | To stop it |
|---|---|---|
| [ipinfo.io](https://ipinfo.io) | Your internet address, to find your town | Set `place` |
| [open-meteo.com](https://open-meteo.com) | Your rough location, for the forecast | |
| [lrclib.net](https://lrclib.net) | The name, artist, album and length of what's playing | Set `lyrics` to `false` |
| [date.nager.at](https://date.nager.at) | Your country and the year, for holidays | |

What you copy is saved on your laptop, unencrypted, in `~/.cache/cliphist`. Passwords are left out if your password manager marks them, like KeePassXC does.
