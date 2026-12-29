# Matching looks

[Back to the front page](../README.md)

unfold can share its colours with the rest of your desktop, and updates them when you change the wallpaper.

- [Window borders](#window-borders)
- [kitty](#kitty)
- [fish](#fish)
- [fastfetch](#fastfetch)
- [Discord](#discord)
- [Thunar](#thunar)
- [Zen](#zen)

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

**The whole look**, with tabs like the workspaces. It needs JetBrains Mono. This replaces your `kitty.conf`, so keep a copy of yours first:

```sh
cp -r ~/Github/unfold/extras/kitty/* ~/.config/kitty/
```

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

To change something, edit `extras/discord/unfold.theme.css` and restart unfold. The copy in the themes folder gets written over.

## Thunar

Splits the window into blocks, with square folders in your wallpaper's colours. Folders are solid, and files are outlines.

```sh
~/Github/unfold/extras/thunar/setup
```

It adds one line to `~/.config/gtk-3.0/gtk.css`, puts Barlow in your fonts, and switches your icons to `unfold`. Other GTK apps get the folders and square menus too. Anything it doesn't draw comes from Papirus. To take it off again:

```sh
~/Github/unfold/extras/thunar/setup undo
```

When the colours change, close Thunar with `thunar -q` and open it again to see them.

If Hyprland makes your windows see-through, leave Thunar out, because it already is. In a Lua config:

```lua
hl.window_rule({ match = { class = "^([Tt]hunar)$" }, opacity = "1.0 override" })
```

## Zen

Square tabs, with a colour for each space. It's a theme for [Sine](https://github.com/CosmoCreeper/Sine), and it has [its own page](https://github.com/ItsXyzzy/Unfold-Zen). Install it from there, and unfold gives it your colours by itself.

If Hyprland makes your windows see-through, leave Zen out, or pages will be too. In a Lua config:

```lua
hl.window_rule({ match = { class = "^zen$" }, opacity = "1.0 override" })
```
