# How it's built

[Back to the front page](../README.md)

A tile is a `Section`, and everything that opens from it is a `Block`, hinged on whichever edge it swings from.

Everything's in folders, and each heading below is one of them. `shell.qml` stays outside, it's what Quickshell opens first, and so does `preview.qml`, a window to try the lock screen in. `setup` and `rescue` are scripts, for setting it up and for when the lock screen breaks.

A file can use anything in its own folder. For the rest it needs a line at the top, like `import qs.parts`. If you forget one, `python3 tests/checks.py` tells you which.

## core

The basics, which everything else asks.

| Files | What they do |
|---|---|
| `Theme.qml` | Colours, sizes and timings |
| `Prefs.qml` | What you've chosen in the settings |
| `Looks.qml` | Looks you've saved, and the codes for sharing them |
| `Hues.qml` | Picks colours from the wallpaper |
| `Hello.qml` | Whether the welcome's up, and the keys it tells you |
| `Borders.qml` | Tells Hyprland the colours for window borders, and gives kitty, Discord, Thunar, Zen and Spotify their colours and backgrounds |

## parts

What everything's made of.

| Files | What they do |
|---|---|
| `Section.qml` | A tile plus the things that unfold from it |
| `Block.qml` | One square, hinged on one edge |
| `Press.qml` | A block you can press |
| `Level.qml` | A draggable meter |
| `Stem.qml`<br>`Entry.qml` | Lists |
| `HoverGate.qml` | Decides which section is open |
| `Reach.qml` | The part of the screen a section can be clicked in |
| `MeterFace.qml`<br>`SwitchFace.qml` | What a closed tile looks like |
| `Icon.qml`<br>`LiveIcon.qml` | The icons, and the ones that change with a level |
| `Marks.qml`<br>`logos/` | Picks a black icon for each app, and the logos it picks from |
| `Label.qml`<br>`Flip.qml` | Text, and text that folds over when it changes |
| `Roller.qml` | Scrolling |
| `Cover.qml`<br>`Sky.qml` | Album art, and the weather as a moving pattern |

## clock

The tile, everything in it, and what keeps time.

| Files | What they do |
|---|---|
| `Clock.qml` | The section |
| `Chrono.qml`<br>`Lines.qml`<br>`History.qml` | The timer, focus sessions and stopwatch, what focus says to you, and how much you've done |
| `Dates.qml`<br>`Places.qml` | Countdowns and holidays, and the time in other cities |
| `Crumble.qml` | The clock's tile while something's running |
| `Rolling.qml` | The digits on it |
| `CalendarPage.qml`<br>`TimerPage.qml`<br>`FocusPage.qml`<br>`WatchPage.qml`<br>`WorldPage.qml`<br>`SoonPage.qml` | What's inside the clock |
| `Flap.qml`<br>`Sand.qml` | One split board digit, and the hourglass |

## launcher

The launcher, and the wallpapers and screenshots you get to from it.

| Files | What they do |
|---|---|
| `Launch.qml`<br>`LauncherTile.qml`<br>`AppTile.qml`<br>`PictureTile.qml` | What the launcher finds, the launcher, one tile in it, and one picture in its wallpaper switcher |
| `Clips.qml`<br>`ClipTile.qml` | What you've copied, and one row of it in the launcher |
| `Wallpapers.qml`<br>`Sun.qml`<br>`Wallpaper.qml`<br>`Film.qml`<br>`Backdrop.qml` | Which wallpaper is up, what part of the day it is, drawing it, playing it if it's a video, and the window it's in |
| `Capture.qml`<br>`CaptureView.qml`<br>`CaptureWindow.qml`<br>`RecordTile.qml` | Takes screenshots and recordings, what you choose with, the window it's in, and the red tile |

## overview

Every workspace at once.

| Files | What they do |
|---|---|
| `Overview.qml`<br>`OverviewWindow.qml` | Whether it's up, and the window it's in |
| `OverviewView.qml` | Where everything goes, the animation, and the keys |
| `OverviewCard.qml`<br>`OverviewShot.qml` | One workspace, and one window you can drag |

## bar

The bar and the rest of its tiles.

| Files | What they do |
|---|---|
| `Bar.qml` | The window |
| `Welcome.qml` | What you see the first time it opens |
| `Workspaces.qml`<br>`Workspace.qml` | The row of them, and one on its own |
| `MediaTile.qml`<br>`Curve.qml`<br>`Verses.qml` | What's playing, and the blocks that draw the equalizer and the lyrics |
| `NotesTile.qml`<br>`NoteTile.qml` | Your notes, and one note on the wall |
| `Volume.qml`<br>`Strip.qml`<br>`StripWindow.qml` | Volume and brightness, the blocks that show them when they change, and the window those are in |
| `WifiTile.qml`<br>`BluetoothTile.qml`<br>`BatteryTile.qml`<br>`PowerTile.qml` | One section each |
| `BellTile.qml`<br>`NoticeCard.qml`<br>`TrayTile.qml` | Notifications, one of them, and one app in the background above them |
| `WeatherTile.qml`<br>`DayTile.qml` | The forecast, and one day of it |
| `VitalsTile.qml`<br>`AppMap.qml`<br>`Tank.qml` | Performance, the map of apps, and a meter |

## services

These fetch things and do things. None of them draw anything.

| Files | What they do |
|---|---|
| `Desktop.qml` | Hyprland |
| `Audio.qml`<br>`Brightness.qml`<br>`Levels.qml` | Volume, brightness, and what to show when either changes |
| `Media.qml` | Players, and the bars that move with your sound (`cava.conf`) |
| `Effects.qml`<br>`Lyrics.qml` | The equalizer in Easy Effects, with its presets in `extras/easyeffects`, and lyrics from lrclib.net |
| `Wifi.qml`<br>`Notices.qml`<br>`Notes.qml`<br>`Weather.qml`<br>`Vitals.qml` | Wi-Fi, notifications, your notes, the forecast and performance readings |

## lock

The lock screen, and anything that asks for your password.

| Files | What they do |
|---|---|
| `Lock.qml`<br>`Locker.qml` | Does the locking, and asks for it |
| `LockScreen.qml`<br>`Slab.qml` | What it looks like, and one block of it |
| `Password.qml`<br>`Finger.qml` | Check your password and fingerprint, with the rules in `pam/` |
| `Permission.qml`<br>`PermissionCard.qml` | Asks for your password for other apps, and what that looks like |

## Tests

GitHub runs these on every pull request. `tests/starts` needs sway, so it's easier to leave that one to GitHub.

| File | What it checks |
|---|---|
| `tests/checks.py` | Settings get saved, icons and links exist, files import the folders they use, and the setup, Thunar and Spotify scripts work and undo themselves. Run it with `python3 tests/checks.py` |
| `tests/starts` | Opens the bar in real Quickshell, on a screen nobody can see |
