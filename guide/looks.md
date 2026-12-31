# Matching looks

[Back to the front page](../README.md)

unfold can share its colours with the rest of your desktop, and updates them when you change the wallpaper.

- [One background for everything](#one-background-for-everything)
- [Window borders](#window-borders)
- [kitty](#kitty)
- [fish](#fish)
- [fastfetch](#fastfetch)
- [Discord](#discord)
- [Thunar](#thunar)
- [Zen](#zen)
- [Spotify](#spotify)

## One background for everything

kitty, Thunar, Discord, Zen and Spotify are made of the same thing as the bar's tiles. Pick smoke, glass, black or white in `!settings` and they all change with it. To leave them on smoke whatever the bar does, set **Themed apps** to **Always smoke**.

Smoke and glass are see-through, and Hyprland's blur is what makes them look frosted:

```lua
hl.config({ decoration = { blur = { enabled = true, size = 5, passes = 4 } } })
```

If you also have `active_opacity` or `inactive_opacity` set, leave these out. Otherwise the writing fades too, and they won't match:

```lua
hl.window_rule({ match = { class = "^(kitty|[Tt]hunar|zen|discord|vesktop|[Ss]potify)$" }, opacity = "1.0 override" })
```

| App | When you change it |
|---|---|
| kitty | Straight away |
| Discord | Straight away, once [window transparency](#discord) is on |
| Thunar | Straight away |
| Spotify | Within a couple of seconds |
| Zen | Straight away if you [let its script run](https://github.com/ItsXyzzy/Unfold-Zen#following-the-bar), or next time it opens |

## Window borders

The window you're using gets its workspace's colour. unfold writes its colours to `~/.local/state/unfold/borders.lua` and asks Hyprland to reload. In a Lua config, this is all you need:

```lua
local colours = dofile(os.getenv("HOME") .. "/.local/state/unfold/borders.lua")
for i = 1, 10 do
    hl.window_rule({
        name = "unfold-workspace-" .. i,
        match = { workspace = tostring(i) },
        border_color = "rgb(" .. colours[(i - 1) % #colours + 1] .. ")",
    })
end
```

Run unfold once first, so the file is there.

## kitty

**Just the colours** for the cursor, selection and links. Add this to the end of `kitty.conf`:

```conf
include ${HOME}/.local/state/unfold/kitty.conf
```

**The whole look**, with tabs like the workspaces. It needs JetBrains Mono. The background goes with the bar's tiles, and white gets darker colours you can read. This replaces your `kitty.conf`, so keep a copy of yours first:

```sh
cp -r ~/Github/unfold/extras/kitty/* ~/.config/kitty/
```

Restart kitty once, or it can't change how see-through it is.

It opens fish, so take out `shell fish` if you use something else.

## fish

Blocks for your folder, the git branch, anything that took over three seconds, and the code when something fails. The branch is green when it's clean, and yellow with how many files changed when it isn't.

```sh
mkdir -p ~/.config/fish/functions
cp ~/Github/unfold/extras/fish/fish_prompt.fish ~/.config/fish/functions/
```

Delete that file to go back to the prompt you had.

## fastfetch

The squares from the logo, with labels in the same colours:

```sh
mkdir -p ~/.config/fastfetch
ln -sf ~/Github/unfold/extras/fastfetch/config.jsonc ~/.config/fastfetch/
```

## Discord

You need [Vencord](https://vencord.dev) or Vesktop. unfold puts the theme in its themes folder by itself. Turn it on in Discord's settings, under **Vencord**, then **Themes**.

To see your wallpaper through it, turn on window transparency in Vencord's own settings, then quit Discord completely and open it again. Without that it still works, but it's dark behind.

On white tiles, names keep the colours their server gave them, so pale ones can be hard to read.

To change something, edit `extras/discord/unfold.theme.css` and restart unfold. The copy in the themes folder gets written over.

## Thunar

Splits the window into blocks, with square folders in your wallpaper's colours. Folders are solid, and files are outlines.

```sh
~/Github/unfold/extras/thunar/setup
```

It adds one line to `~/.config/gtk-3.0/gtk.css`, puts Barlow in your fonts, switches your icons to `unfold`, and makes a small theme that adds the colours to the GTK theme you already use. That theme gets a new name each time the colours change, like `unfold-1884150153`, because that's how open windows know to update. Other GTK apps get the folders and square menus too. Anything it doesn't draw comes from Papirus. To take it off again:

```sh
~/Github/unfold/extras/thunar/setup undo
```

## Zen

Square tabs, with a colour for each space. It's a theme for [Sine](https://github.com/CosmoCreeper/Sine), and it has [its own page](https://github.com/ItsXyzzy/Unfold-Zen). Install it from there, and unfold gives it your colours and tiles by itself. In its settings, **Tiles** should be on **Match the bar**.

## Spotify

Everything's a tile, and each song has the colour closest to its cover. What's playing gets big tiles on Home that swap places when the song changes, the player fills up as the song goes, and the bars follow the actual music.

You need [Spicetify](https://spicetify.app) working first. Then:

```sh
~/Github/unfold/extras/spotify/setup
```

It puts Barlow in your fonts, links the theme into Spicetify's `Themes` folder and switches to it, which restarts Spotify. To go back to the theme you had:

```sh
~/Github/unfold/extras/spotify/setup undo
```

Spotify can't be see-through on Linux, so the frost is a blurred copy of your wallpaper, lined up with the real one. Other windows behind it won't show, and a live wallpaper stays still.

After Spotify updates, run `spicetify backup apply` like you would with any theme. If an update moves things around and the big tiles stop working, the colours and squares carry on without them. The script only reads the two files unfold leaves next to Spotify's own, and the covers Spotify has already loaded, to pick colours from them.
