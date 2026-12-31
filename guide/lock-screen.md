# Lock screen

[Back to the front page](../README.md)

## Try it safely

First, in an ordinary window. This can't lock you out:

```sh
qs -p ~/Github/unfold/preview.qml
```

Then the real thing. With the bar running, this really locks, then opens by itself after 30 seconds:

```sh
qs -p ~/Github/unfold ipc call lock practice
```

The Lock and Sleep buttons use the real one, without the 30 seconds. To leave locking to another shell, set `lock` to `false` in `core/Theme.qml`.

## If you get stuck

It should never come to this, but set it up before you rely on the lock screen.

**1. Beforehand**, add this to your Hyprland config. Without it, Hyprland won't let a new lock screen take over from a crashed one. In a Lua config:

```lua
hl.config({ misc = { allow_session_lock_restore = true } })
```

**2. When you're stuck**, press Ctrl+Alt+F3, log in, and run this:

```sh
~/Github/unfold/rescue
```

It starts unfold again with the practice lock, and tells you which keys take you back. Then type your password, or wait 30 seconds. It works even if the lock screen has crashed, and your apps stay open.

**3. If all else fails**, this always gets you out, but closes everything you had open:

```sh
loginctl terminate-user $USER
```

To rehearse, save your work, lock the screen, press Ctrl+Alt+F3 and run `~/Github/unfold/rescue crash`. Then do step 2.

## Lock when you're away

Install [hypridle](https://github.com/hyprwm/hypridle), start it with Hyprland, and put this in `~/.config/hypr/hypridle.conf`:

```ini
general {
    lock_cmd = qs -p ~/Github/unfold ipc call lock lock
    before_sleep_cmd = loginctl lock-session
    inhibit_sleep = 3
}
listener {
    timeout = 300
    on-timeout = loginctl lock-session
}
```

That locks after five minutes, and before the laptop sleeps. `inhibit_sleep = 3` makes sleep wait until the screen has really locked.

## Good to know

- Type your password, or touch the fingerprint reader. The green tile means the reader's listening
- Fingerprints need `fprintd`, with a finger added by `fprintd-enroll`
- Escape clears what you've typed
- Wrong tries are never counted, so typos can't block your account
- Notifications show how many and from which apps, never what they say
- It uses the same wallpaper as the desktop
