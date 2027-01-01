# Using it

[Back to the front page](../README.md)

Hover a tile to open it. These are the things you might not find by yourself.

| On the bar | In the launcher | Everywhere else |
|---|---|---|
| [Workspaces](#workspaces)<br>[Overview](#overview)<br>[Weather](#weather)<br>[Clock](#clock)<br>[Performance](#performance)<br>[Music](#music)<br>[Notes](#notes)<br>[Volume](#volume)<br>[Wi-Fi](#wi-fi)<br>[Bluetooth](#bluetooth)<br>[Notifications](#notifications)<br>[Battery](#battery)<br>[Power](#power) | [Launcher](#launcher)<br>[Welcome](#welcome)<br>[Settings](#settings)<br>[Clipboard](#clipboard)<br>[Screenshots and recording](#screenshots-and-recording)<br>[Wallpaper](#wallpaper) | [Volume and brightness keys](#volume-and-brightness-keys)<br>[Password prompt](#password-prompt)<br>[Lock screen](lock-screen.md) |

## Launcher

- Hover it, or open it from the [keyboard](setup.md#keys). Start typing to search
- Arrow keys move, Enter opens, Escape clears and then closes
- Sums work: `12*4`, `15% * 80`, `(3+4)^2`. Enter copies the answer
- Start with `!` to see everything unfold can do: clipboard, wallpaper, lock, sleep, restart, shut down, mute. `!w` and Enter is enough for the wallpaper. Typing the name without the `!` finds them too
- The ones you can't take back need Enter twice
- Start with `>` to run a shell command, like `> firefox`
- Your most opened apps get the biggest tiles. Scroll or keep pressing down for the rest

## Welcome

The first time unfold opens, it labels the tiles and tells you which keys open what. Hover something and it folds away until you're done, and **Got it** puts it away for good. Type `!welcome` in the launcher to see it again.

It knows the keys the [setup script](setup.md#the-setup-script) gave you, but not ones you added by hand.

## Settings

Type `!settings` in the launcher.

- Tab goes through the pages: Look, Bar, Time and Saved
- Everything changes as you pick it. Enter keeps it, Escape puts it all back
- Tiles can be smoke, glass, black or white. White changes the menus too, but not the lock screen or the password prompt
- Themed apps are kitty, Thunar, Discord, Zen and Spotify, if you use [their themes](looks.md). They match the tiles, or stay on smoke whatever you pick
- App icons are black, so they match the rest of the bar. Colour uses your icon theme instead. The tray always keeps its own
- Workspaces can be numbers, dots or kanji. Kanji need a font that has them, like `noto-fonts-cjk`
- Bottom puts the bar along the bottom of the screen, with everything unfolding upwards
- Tucks away folds the bar into the edge of the screen and gives windows the space. Touch that edge to get it back. It also looks in when you change workspace
- Surprise me shuffles the look. It leaves alone what's shown and how the bar behaves
- Time has a 12 hour clock, weeks that start on Sunday, and °F with mph. A new install goes by your system's language

### A wallpaper for the time of day

Follows the sun puts up Morning when the sun rises, Dusk around sunset, and Night after that, with the colours to match. It keeps to the moving ones if that's what you had up. Picking a wallpaper yourself stops it.

To use your own pictures, put three called `Morning`, `Dusk` and `Night` in the `Wallpaper` folder instead.

### Saved looks and codes

- Save this look keeps the tiles, layout, colours and wallpaper you have now. Click one to put it on, or point at it for a cross. It keeps up to twelve
- Copy its code gives you something short to share, like `glass-strip-dots-night`
- Paste a code into the launcher and press Enter to try it. Then Enter keeps it, and Escape goes back to yours
- Codes only ever change how it looks. Your clock, units, hidden tiles and which end of the screen the bar is on stay as they are. Wallpapers are only in there if they're ones unfold comes with

## Clipboard

Type `!clipboard` in the launcher.

- Type to search. Enter copies it again, Delete forgets it, Escape goes back
- It remembers the last 300 things, including pictures, until you use "Empty clipboard"

## Screenshots and recording

Type `!screenshot` or `!record` in the launcher.

- Drag a box, or click a window. Space takes the whole screen, Enter takes what's lit up, Tab swaps between a picture and a video, Escape cancels
- Pictures are copied, and saved in `~/Pictures/Screenshots`. Videos go in `~/Videos/Recordings`
- Choose whether a video has the laptop's sound, your microphone, both or neither. It remembers
- Click the red tile in the bar to stop recording, or press the same key again. Restarting unfold doesn't stop it

## Wallpaper

Type `!wallpaper` in the launcher.

- Left and right change it as you go. Scrolling, or clicking a picture, works too
- Up and down change the colours: yours, or six from the wallpaper. Distinct ones are easier to tell apart, close ones are truer to the picture
- Enter keeps it. Escape puts back what you had
- Wallpaper colours never include red, because that's for warnings

About the files:

- unfold comes with four, and a moving version of each: Dusk, Morning, Night and Autumn
- Put your own in the `Wallpaper` folder. Git ignores those, so they stay on your computer
- The desktop and the lock screen always show the same one
- To use a different folder, set `wallpapers` in `core/Theme.qml`
- Videos work too: mp4, webm, mkv, mov and gif. They never make a sound
- A video plays all the time when you're plugged in. On battery, it only plays while there are no windows on the workspace. It holds still behind anything fullscreen, on the lock screen, and in power saver mode

## Workspaces

- One small square per open window
- Click: go there. Scroll: next or previous
- Hover: a map of its windows. Click one to jump to it
- Red means something there wants attention
- Special workspaces show up after the numbers once there's a window in one. Click to open or close it
- Name a special workspace `discord`, `music`, `mail`, `browser`, `notes`, `code`, `terminal`, `files` or `games` and it gets an icon, or a kanji if that's what your numbers are. Others get their first letter, or 特

## Overview

Every workspace at once, special ones too. Type `!overview` in the launcher, or [give it a key](setup.md).

- Click a window or a workspace: go there
- Drag a window onto another workspace: move it. Escape puts it back
- Middle click a window, or click its cross: close it
- `1` to `0`, or the arrows and Enter, work as well. Escape goes back to where you were

The windows on your own workspace keep moving while it's open. The rest are pictures from when you opened it, as apps don't draw anything while they're hidden.

## Weather

- The tile says what's about to change, or the temperature if nothing is
- Hover a day to turn everything above it into that day
- Click the tile: check again now

## Clock

While something's running, the tile shows the time and a wall of little blocks. The wall comes apart from its open end as time runs out. With more than one thing running, the one that ends first leads and the others get a small square each.

- Middle click the tile: pause or carry on
- Click it when a timer's done: put it away
- Everything keeps going if you restart unfold, and still ends on time

What's inside:

- **Calendar**: click the date. Scroll or use the arrows to change month, and click a day to count down to it. Holidays have a pink dot
- **Timer**: scroll the digits, or pick a length. `!timer 10` in the launcher starts one straight away. So do `!timer 90s` and `!timer 1h30`
- **Focus**: four rounds with breaks between. Scroll a length to change it. Quiet stops notifications while you focus, and only turns off what it turned on. The seven days at the bottom open your history. Add your own words in `Lines.qml`
- **Stopwatch**: scroll the laps for older ones
- **World**: up to five cities. Hover one for its next sunrise or sunset, and click its sun or moon to remove it
- **Coming up**: your countdowns, and public holidays

## Performance

- The tile is a live graph of how busy the processor is
- Inside: the last while of processor load, graphics, memory, every thread, and network speed
- The map shows what's running. Bigger means it's using more. Switch between memory and processor above it
- Hover an app for a cross. Click it twice to ask that app to close. Anything the desktop needs can't be closed
- It hides on narrow screens when there's music, to leave room

## Music

- Only there when something can play
- Click the tile: play or pause. Click the cover or the song, or middle click the tile: go to the app
- Drag the time to move through the track
- The bars are your sound, bass on the left and treble on the right. They need [cava](https://github.com/karlstav/cava) installed. Change how they move in `cava.conf`
- With more than one app playing, each gets a letter. Click one to switch

### Equalizer

Runs the equalizer in [Easy Effects](https://github.com/wwmm/easyeffects), version 8.2.8 or newer. If it isn't running, click the message to start it.

unfold adds seven presets to it: Flat, Bass, Warm, Voices, Bright, Punch and Small speakers. Your own show up next to them, as long as they have an Equalizer in them.

- Drag across the bars to draw a curve. Right click a bar: back to 0
- The buttons, left to right: on or off, previous preset, next preset, flat
- Changes are live but never saved over your presets. Load a preset again to undo them

### Lyrics

- They follow the song. Click a line to jump to it

## Notes

- Type in the box and press Enter to keep a note. Or type `!note buy milk` in the launcher
- Click a note to write in it, and the plus for a new page. It saves as you go. Escape goes back
- Click a box to tick it off. Type `[]` and a space to start a list, or use the button to turn every line into one
- Click a link to open it. Right click it to change it
- **Bin it** asks again first, and puts the note in your trash
- Scroll, or click the number in the corner, for the rest. It shows your newest 80

Each note's a Markdown file in `Documents/Notes`, so Obsidian or any editor can open them too. If something else changes a note while you're writing in it, yours is saved next to it. Really long ones open in your text editor. To keep them somewhere else, change `notes` in `core/Theme.qml`.

## Volume

- The tile fills up as it gets louder
- Hover: open
- Click the tile: mute
- Scroll on the tile or any level: 5% steps
- Drag a level: set it
- Click an app's letter, or middle click any level: mute
- Click an output: switch to it

## Volume and brightness keys

- Blocks fold out from the right of the screen when either one changes, whatever changed it, and go away by themselves
- While they're out, drag up and down them or scroll
- They don't show while the volume section is open, since it says the same thing
- The keys themselves are set in your Hyprland config

## Wi-Fi

- The icon shows how strong the signal is. All faint means it's on but not connected
- Click the tile: on or off. Click a row: connect or disconnect
- New network: click it, type the password, Enter. Hold the eye to see what you've typed. Escape backs out
- If the password's wrong it tells you and asks again, even for a network you've joined before
- Hover a saved network for a cross. Click it twice to forget the network
- Networks that need a username, like eduroam, still have to be set up elsewhere

## Bluetooth

- Click the tile: on or off. Click a row: connect or disconnect
- A square under the icon for each device that's connected
- "Add a device" looks for anything nearby. Put yours in pairing mode, then pick it
- Hover a device for a cross. Click it twice to forget the device
- Devices that make you type or confirm a code may refuse to pair

## Notifications

- Click a card to open it, right click to dismiss it. If the app's in a special workspace, that opens too
- Each shows the app's icon, and the picture it came with if there is one
- Scroll the list to see older ones. The strip under the bell shows how far down you are
- Click the bell for quiet mode. Urgent ones still come through
- Apps running in the background sit in a row at the top. Click one to open it, right click for its menu

## Battery

- The icon drains with the battery, and climbs over and over while it's charging
- Green means plugged in, red means 15% or less
- Click a mode to switch power profile

## Power

- Click to lock or sleep
- Hold for a second to restart or shut down
- Sleep locks first

## Password prompt

- Pops up when an app needs your password to change something on the system. Try it with `pkexec true`, which does nothing
- Starts with your account. If others can approve it too, click the name to switch
- Enter sends it, Escape cancels

## Tiles that change by themselves

- Weather is mostly what's coming next, with a quick look at something else now and then
- Performance does the same with temperature and memory
- Music goes round the title, the words being sung, and the bars. The bars fill in when nobody's singing
- They hold still in power saver mode. Set `ticker` to `false` in `core/Theme.qml` to stop them for good
