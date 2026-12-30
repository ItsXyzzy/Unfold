# How it's built

[Back to the front page](../README.md)

A tile is a `Section`, and everything that opens from it is a `Block`, hinged on whichever edge it swings from.

## The basics

| Files | What they do |
|---|---|
| `Bar.qml` | The window |
| `Theme.qml` | Colours, sizes and timings |
| `Prefs.qml` | What you've chosen in the settings |
| `Looks.qml` | Looks you've saved, and the codes for sharing them |
| `Hues.qml` | Picks colours from the wallpaper |
| `Borders.qml` | Tells Hyprland the colours for window borders, and gives kitty, Discord, Thunar, Zen and Spotify their colours and backgrounds |

## Parts everything is made of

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
| `Flip.qml` | Text that folds over when it changes |
| `Roller.qml` | Scrolling |

## The clock

| Files | What they do |
|---|---|
| `Chrono.qml`<br>`Lines.qml`<br>`History.qml` | The timer, focus sessions and stopwatch, what focus says to you, and how much you've done |
| `Dates.qml`<br>`Places.qml` | Countdowns and holidays, and the time in other cities |
| `Crumble.qml` | The clock's tile while something's running |
| `Rolling.qml` | The digits on it |
| `CalendarPage.qml`<br>`TimerPage.qml`<br>`FocusPage.qml`<br>`WatchPage.qml`<br>`WorldPage.qml`<br>`SoonPage.qml` | What's inside the clock |
| `Flap.qml`<br>`Sand.qml` | One split board digit, and the hourglass |

## Launcher, wallpaper and capture

| Files | What they do |
|---|---|
| `Launch.qml`<br>`LauncherTile.qml`<br>`AppTile.qml`<br>`PictureTile.qml` | What the launcher finds, the launcher, one tile in it, and one picture in its wallpaper switcher |
| `Clips.qml`<br>`ClipTile.qml` | What you've copied, and one row of it in the launcher |
| `Wallpapers.qml`<br>`Sun.qml`<br>`Wallpaper.qml`<br>`Film.qml`<br>`Backdrop.qml` | Which wallpaper is up, what part of the day it is, drawing it, playing it if it's a video, and the window it's in |
| `Capture.qml`<br>`CaptureView.qml`<br>`CaptureWindow.qml`<br>`RecordTile.qml` | Takes screenshots and recordings, what you choose with, the window it's in, and the red tile |

## The overview

| Files | What they do |
|---|---|
| `Overview.qml`<br>`OverviewWindow.qml` | Whether it's up, and the window it's in |
| `OverviewView.qml` | Where everything goes, the animation, and the keys |
| `OverviewCard.qml`<br>`OverviewShot.qml` | One workspace, and one window you can drag |

## Other tiles

| Files | What they do |
|---|---|
| `Workspace.qml`<br>`Clock.qml`<br>`MediaTile.qml`<br>`NotesTile.qml`<br>`Volume.qml`<br>`WifiTile.qml`<br>`BluetoothTile.qml`<br>`BellTile.qml`<br>`BatteryTile.qml`<br>`PowerTile.qml` | The sections, made from the parts above |
| `Desktop.qml`<br>`Wifi.qml`<br>`Notices.qml`<br>`Media.qml`<br>`Notes.qml` | Hyprland, Wi-Fi, notifications, players and your notes |
| `NoteTile.qml` | One note on the wall |
| `Audio.qml` | PipeWire |
| `Weather.qml`<br>`WeatherTile.qml`<br>`DayTile.qml`<br>`Sky.qml` | The forecast, its section, one day, and the pixel sky |
| `Vitals.qml`<br>`VitalsTile.qml`<br>`AppMap.qml`<br>`Tank.qml` | Performance readings, their section, the map of apps, and a meter |
| `Effects.qml`<br>`Lyrics.qml` | The equalizer in Easy Effects, with its presets in `extras/easyeffects`, and lyrics from lrclib.net |
| `Curve.qml`<br>`Verses.qml` | The blocks that draw the equalizer and the lyrics |
| `NoticeCard.qml` | One notification |
| `Cover.qml` | Album art |
| `TrayTile.qml` | One app in the background, above the notifications |
| `Levels.qml`<br>`Brightness.qml`<br>`Strip.qml`<br>`StripWindow.qml` | Volume and brightness, the blocks that show them, and the window they're in |

## Lock screen and passwords

| Files | What they do |
|---|---|
| `Lock.qml`<br>`Locker.qml` | Does the locking, and asks for it |
| `LockScreen.qml`<br>`Slab.qml` | What it looks like, and one block of it |
| `Password.qml`<br>`Finger.qml` | Check your password and fingerprint, with the rules in `pam/` |
| `preview.qml` | A window to try the lock screen in |
| `Permission.qml`<br>`PermissionCard.qml` | Asks for your password for other apps, and what that looks like |

## Tests

GitHub runs these on every pull request. `tests/starts` needs sway, so it's easier to leave that one to GitHub.

| File | What it checks |
|---|---|
| `tests/checks.py` | Settings get saved, icons and links exist, and the Thunar and Spotify scripts work and undo themselves. Run it with `python3 tests/checks.py` |
| `tests/starts` | Opens the bar in real Quickshell, on a screen nobody can see |
