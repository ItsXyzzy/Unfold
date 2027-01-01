#!/usr/bin/env python3
"""Quick checks for things that break without saying so. Run it with: python3 tests/checks.py
It only needs Python. Nothing here touches your own settings, everything happens in a temporary home."""

import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SIX = ["FF6B97", "FF8F4A", "FFD23F", "4FE0A0", "58B4FF", "B08CFF"]
WHITE = ["#FFFFFF", "#FFFFFF", "#120C20", "#E3DDEF"]
BLACK = ["#000000", "#000000", "#FFFFFF", "#3A2F56"]


def read(name):
    return (ROOT / name).read_text()


def parts():
    """Every file the bar's made of."""
    return [file for file in ROOT.rglob("*.qml") if ".git" not in file.parts]


class Settings(unittest.TestCase):
    """A new setting has to go in five places in Prefs.qml. Miss one and it just doesn't save."""

    prefs = read("core/Prefs.qml")
    rows = re.findall(r'\{ page: "\w+", key: "(\w+)", name: "[^"]+", options: \[(.*)\] \}', prefs)

    def test_every_row_is_wired_up(self):
        self.assertGreater(len(self.rows), 10, "couldn't find the rows in Prefs.qml")
        saved = re.search(r"function all\(\): var \{\s*return \{(.*?)\}", self.prefs, re.S).group(1)
        saved = re.findall(r"\w+", saved)
        usual = self.prefs[self.prefs.index("var usual:"):self.prefs.index("// smoke, glass, black or white")]
        for key, _ in self.rows:
            with self.subTest(setting=key):
                self.assertRegex(self.prefs, rf"property (string|var) {key}:", "has no property")
                self.assertIn(key, saved, "isn't in all(), so it won't be saved")
                self.assertRegex(usual, rf"\b{key}:", "has nothing to start as")

    def test_defaults_can_be_picked(self):
        usual = dict(re.findall(r'^            (\w+): "(\w+)"', self.prefs, re.M))
        for key, options in self.rows:
            if key in usual:
                with self.subTest(setting=key):
                    self.assertIn(usual[key], re.findall(r'\["(\w+)"', options))


class Icons(unittest.TestCase):
    """An icon that isn't in Icon.qml shows up as nothing at all."""

    def test_they_all_exist(self):
        drawn = set(re.findall(r'^\s+"?([\w-]+)"?: \{ fill:', read("parts/Icon.qml"), re.M))
        self.assertGreater(len(drawn), 30, "couldn't find the icons in Icon.qml")
        for file in parts():
            text = file.read_text()
            used = re.findall(r'\bicon: "([\w-]+)"', text)
            for block in re.findall(r"\bIcon \{([^{}]*)", text):
                used += re.findall(r'\bname: "([\w-]+)"', block)
            for name in used:
                with self.subTest(file=file.name, icon=name):
                    self.assertIn(name, drawn)


class Folders(unittest.TestCase):
    """A file only sees its own folder and what it imports. Forget one and it can go unnoticed until you open that part."""

    def test_imports(self):
        home = {file.stem: file.parent.name for file in parts() if file.parent != ROOT}
        self.assertEqual(len(home) + 2, len(parts()), "two files have the same name, or there's a new one outside the folders")
        for file in parts():
            text = file.read_text()
            code = re.sub(r'"(?:\\.|[^"\\\n])*"', '""', text)
            code = re.sub(r"/\*.*?\*/", "", re.sub(r"//.*", "", code), flags=re.S)
            # Theme.pink, Block { and property Block one
            used = set(re.findall(r"(?<![\w.])([A-Z]\w*)(?=\.\w| \{| \w+(?::|$))", code, re.M))
            needs = {home[name] for name in used if name in home} - {file.parent.name}
            with self.subTest(file=str(file.relative_to(ROOT))):
                self.assertEqual(set(re.findall(r"^import qs\.(\w+)$", text, re.M)), needs, "imports on the left, folders it uses on the right")


class Themes(unittest.TestCase):
    """Borders.qml fills in names other files have to have, and sed doesn't mind when they don't."""

    borders = read("core/Borders.qml")

    def test_every_look_has_a_background(self):
        looks = re.search(r'key: "tiles".*?options: (\[\[.*?\]\])', read("core/Prefs.qml")).group(1)
        skins = re.search(r"var skins: \(\{(.*?)\}\)", self.borders, re.S).group(1)
        self.assertEqual(re.findall(r'\["(\w+)"', looks), re.findall(r"^\s+(\w+): \{", skins, re.M))

    def test_discord_has_every_name(self):
        theme = read("extras/discord/unfold.theme.css")
        for name in ["pink", "orange", "yellow", "green", "blue", "violet", "tile", "solid", "paper", "lift", "deepen"]:
            with self.subTest(name=name):
                self.assertEqual(len(re.findall(rf"^\s+--unfold-{name}: [^;]*;", theme, re.M)), 1)
        for name in re.findall(r"var\(--unfold-(\w+)\)", theme):
            with self.subTest(uses=name):
                self.assertIn(f"--unfold-{name}: ", theme)


class Thunar(unittest.TestCase):
    """Runs the real scripts, with a stand-in for gsettings that keeps its settings in files."""

    def setUp(self):
        self.home = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.home)
        self.data = self.home / ".local/share"
        self.config = self.home / ".config/gtk-3.0"
        self.colours = self.home / ".local/state/unfold/gtk.css"
        self.look = self.home / "look"
        fake = self.home / "bin"
        for folder in (fake, self.look, self.config):
            folder.mkdir(parents=True)
        (fake / "gsettings").write_text(
            f'#!/bin/sh\ncase $1 in get) echo "\'$(cat "{self.look}/$3")\'" ;; set) echo "$4" > "{self.look}/$3" ;; esac\n')
        # So this can't close your Thunar
        for name in ("thunar", "fc-cache"):
            (fake / name).write_text("#!/bin/sh\n")
        for file in fake.iterdir():
            file.chmod(0o755)
        (self.look / "gtk-theme").write_text("Mine")
        (self.look / "icon-theme").write_text("Papirus")
        (self.config / "gtk.css").write_text('@import url("other.css");\nwindow { color: red; }\n')
        theme = self.home / ".themes/Mine/gtk-3.0"
        theme.mkdir(parents=True)
        (theme / "gtk.css").write_text("")
        self.env = {"HOME": str(self.home), "PATH": f"{fake}:{os.environ['PATH']}"}

    def run_script(self, name, *words):
        done = subprocess.run([ROOT / "extras/thunar" / name, *words], env=self.env, capture_output=True, text=True)
        self.assertEqual((done.returncode, done.stderr), (0, ""))

    def set_to(self, what):
        return (self.look / what).read_text().strip()

    def test_colours(self):
        self.run_script("dress", *SIX, *WHITE)
        made = self.colours.read_text()
        self.assertIn("@define-color pink #FF6B97;", made)
        self.assertIn("@define-color paper #120C20;", made)
        # Just the six keeps the background it had
        self.run_script("dress", *SIX[::-1])
        made = self.colours.read_text()
        self.assertIn("@define-color pink #B08CFF;", made)
        self.assertIn("@define-color paper #120C20;", made)

    def test_only_uses_colours_it_makes(self):
        self.run_script("dress", *SIX)
        css = read("extras/thunar/unfold.css")
        made = re.findall(r"@define-color (\w+)", self.colours.read_text() + css)
        used = set(re.findall(r"@(\w+)", re.sub(r"/\*.*?\*/", "", css, flags=re.S))) - {"define", "import"}
        self.assertEqual(used - set(made), set())

    def test_left_alone_if_you_have_not_set_it_up(self):
        self.run_script("dress", *SIX, *WHITE)
        self.assertEqual(self.set_to("gtk-theme"), "Mine")
        self.assertFalse((self.data / "icons").exists())

    def test_open_windows_update(self):
        self.run_script("setup")
        self.run_script("dress", *SIX, *BLACK)
        before = self.set_to("gtk-theme")
        self.run_script("dress", *SIX, *BLACK)
        self.assertEqual(self.set_to("gtk-theme"), before, "changed for no reason")
        # GTK only looks again if the name's different
        self.run_script("dress", *SIX, *WHITE)
        after = self.set_to("gtk-theme")
        self.assertNotEqual(after, before)
        self.assertEqual([one.name for one in (self.data / "themes").iterdir()], [after], "left old ones behind")
        theme = (self.data / "themes" / after / "gtk-3.0/gtk.css").read_text()
        self.assertIn("/.themes/Mine/gtk-3.0/gtk.css", theme, "lost the theme you had")
        self.assertIn("@define-color tile #FFFFFF;", theme)

    def test_icons_are_filled_in(self):
        self.run_script("setup")
        icons = list((self.data / "icons/unfold").rglob("*.svg"))
        self.assertGreater(len(icons), 50)
        for icon in icons:
            self.assertNotIn("{", icon.read_text(), icon.name)

    def test_undo_puts_everything_back(self):
        before = (self.config / "gtk.css").read_text()
        self.run_script("setup")
        self.run_script("setup")
        self.assertEqual((self.config / "gtk.css").read_text().count("unfold.css"), 1, "added itself twice")
        self.run_script("setup", "undo")
        self.assertEqual((self.config / "gtk.css").read_text(), before)
        self.assertEqual((self.set_to("gtk-theme"), self.set_to("icon-theme")), ("Mine", "Papirus"))


class Spotify(unittest.TestCase):
    """The same for Spotify, with a stand-in for spicetify that only changes its settings."""

    def setUp(self):
        self.home = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.home)
        self.config = self.home / ".config/spicetify/config-xpui.ini"
        self.app = self.home / "spotify/Apps/xpui"
        self.picture = self.home / "My wallpaper.PNG"
        fake = self.home / "bin"
        for folder in (fake, self.app, self.config.parent):
            folder.mkdir(parents=True)
        self.picture.write_bytes(b"a picture")
        self.config.write_text(f"[Setting]\nspotify_path           = {self.home}/spotify/\ncurrent_theme          = Mine\ncolor_scheme           = Dark\n")
        (fake / "spicetify").write_text(
            '#!/bin/sh\n[ "$1" = config ] || exit 0\nshift\n'
            f'while [ $# -ge 2 ]; do sed -i "s|^$1 *=.*|$1 = $2|" "{self.config}"; shift 2; done\n')
        (fake / "fc-cache").write_text("#!/bin/sh\n")
        for file in fake.iterdir():
            file.chmod(0o755)
        self.env = {"HOME": str(self.home), "PATH": f"{fake}:{os.environ['PATH']}"}
        self.looks = [*(f"#{one}" for one in SIX), "rgba(18, 12, 32, 0.8)", "#120C20", "#FFFFFF", "#3A2F56", "dark"]

    def run_script(self, name, *words):
        done = subprocess.run([ROOT / "extras/spotify" / name, *map(str, words)], env=self.env, capture_output=True, text=True)
        self.assertEqual((done.returncode, done.stderr), (0, ""))

    def told(self):
        return json.loads((self.app / "unfold.json").read_text())

    def test_left_alone_if_you_have_not_set_it_up(self):
        self.run_script("dress", *self.looks, self.picture)
        self.assertEqual(list(self.app.iterdir()), [])

    def test_tells_spotify(self):
        self.run_script("dress", *self.looks, self.picture)
        self.run_script("setup")
        told = self.told()
        self.assertEqual((told["pink"], told["tile"], told["scheme"]), ("#FF6B97", "rgba(18, 12, 32, 0.8)", "dark"))
        self.assertRegex(told["wallpaper"], r"^unfold-wallpaper\.png\?\d+$")
        self.assertEqual((self.app / "unfold-wallpaper.png").read_bytes(), b"a picture")
        # A new picture needs a new address, or Spotify keeps showing the old one
        self.picture.write_bytes(b"another")
        self.run_script("dress", *self.looks, self.picture)
        self.assertNotEqual(self.told()["wallpaper"], told["wallpaper"])
        self.run_script("dress", *self.looks, "")
        self.assertEqual(self.told()["wallpaper"], "")

    def test_theme_takes_what_it_is_told(self):
        self.run_script("dress", *self.looks, self.picture)
        self.run_script("setup")
        theme = read("extras/spotify/theme.js")
        for name in self.told():
            with self.subTest(name=name):
                self.assertRegex(theme, rf'"{name}"|\.{name}\b')
        css = read("extras/spotify/user.css")
        made = set(re.findall(r"(--uf-[\w-]+):", css))
        self.assertEqual(set(re.findall(r"var\((--uf-[\w-]+)", css)) - made, set())

    def test_undo_puts_everything_back(self):
        before = self.config.read_text().split()
        self.run_script("dress", *self.looks, self.picture)
        self.run_script("setup")
        self.run_script("setup")
        self.assertIn("current_theme = unfold", self.config.read_text())
        self.run_script("setup", "undo")
        self.assertEqual(self.config.read_text().split(), before)
        self.assertEqual(list(self.app.iterdir()), [])
        self.assertFalse((self.config.parent / "Themes/unfold").is_symlink())

    @unittest.skipUnless(shutil.which("node"), "needs node")
    def test_script_makes_sense(self):
        done = subprocess.run(["node", "--check", ROOT / "extras/spotify/theme.js"], capture_output=True, text=True)
        self.assertEqual(done.stderr, "")


class Setup(unittest.TestCase):
    """Runs the setup script in a pretend home, with a pretend Hyprland, Quickshell and pacman."""

    BINDS = "bind\n\tmodmask: 64\n\tsubmap: \n\tkey: V\n\tkeycode: 0\n\tcatchall: false\n\tdescription: \n\tdispatcher: exec\n\targ: pavucontrol\n\n"

    def setUp(self):
        self.home = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.home)
        self.bin = self.home / "bin"
        self.bin.mkdir()
        self.hypr = self.home / ".config/hypr"
        self.hypr.mkdir(parents=True)
        for tool in "bash env awk cat chmod cmp cp cut dirname grep head id ln mkdir mv printf readlink rm sed sleep sort tail touch".split():
            (self.bin / tool).symlink_to(shutil.which(tool))
        self.fake("qs", 'case "$1" in --version) echo "Quickshell 0.3.0 (revision abc)";; ipc) [ -e ~/open ];; -d) touch ~/open;; kill) rm ~/open;; esac')
        self.fake("hyprctl", f"case \"$1\" in binds) printf '{self.BINDS}';; configerrors) cat ~/errors 2>/dev/null;; esac")
        self.fake("pacman", 'case "$1" in -T) shift; for p; do echo "$p"; done;; *) echo "$@" >> ~/pacman;; esac')
        self.fake("sudo", '"$@"')
        self.fake("pgrep", "exit 1")
        self.fake("id", "echo 1000")

    def fake(self, name, what):
        file = self.bin / name
        file.unlink(missing_ok=True)
        file.write_text(f"#!/bin/bash\n{what}\n")
        file.chmod(0o755)

    def run_it(self, *words, answers="", fine=True):
        done = subprocess.run([self.bin / "bash", ROOT / "setup", *words], input=answers, capture_output=True, text=True,
            env={"HOME": str(self.home), "PATH": str(self.bin), "WAYLAND_DISPLAY": "wayland-1"})
        self.assertEqual(done.stderr, "")
        if fine:
            self.assertEqual(done.returncode, 0, done.stdout)
        return done.stdout

    def everything(self):
        return {str(f.relative_to(self.home)): f.read_text() for f in self.home.rglob("*") if f.is_file() and self.bin not in f.parents}

    def test_no_to_everything_changes_nothing(self):
        (self.hypr / "hyprland.lua").write_text("-- mine\n")
        before = self.everything()
        self.run_it(answers="")
        self.assertEqual(self.everything(), before)

    def test_lua(self):
        # Doesn't end in a new line, on purpose
        (self.hypr / "hyprland.lua").write_text('require("mine")')
        said = self.run_it(answers="n\n" + "y\n" * 9)
        self.assertEqual((self.hypr / "hyprland.lua").read_text(), 'require("mine")\n-- unfold, the bar\nrequire("unfold")\n')
        self.assertEqual((self.hypr / "hyprland.lua.before-unfold").read_text(), 'require("mine")')
        own = (self.hypr / "unfold.lua").read_text()
        self.assertIn(f"XDG_CURRENT_DESKTOP; qs -p '{ROOT}'\")", own)
        self.assertIn('hl.bind("SUPER + Tab"', own)
        self.assertIn("Super + V is already doing something", said)
        self.assertIn('hl.bind("SUPER + SHIFT + V"', own)
        self.assertNotIn('hl.bind("SUPER + V"', own)
        self.assertTrue((self.home / "open").exists(), "it wasn't opened")

        # What the welcome tells you
        self.assertIn("launcher clipboard|Super + Shift + V\n", (self.home / ".local/state/unfold/keys").read_text())

        # Again, nothing should be there twice
        self.run_it(answers="n\n" + "y\n" * 9)
        self.assertEqual((self.hypr / "hyprland.lua").read_text().count("unfold"), 2)
        self.assertEqual((self.hypr / "unfold.lua").read_text(), own)

        if lua := shutil.which("lua") or shutil.which("lua5.4"):
            pretend = """local any = setmetatable({}, { __index = function(t) return t end, __call = function() end }); hl = any; dofile(arg[1])"""
            (self.home / "try.lua").write_text(pretend)
            done = subprocess.run([lua, self.home / "try.lua", self.hypr / "unfold.lua"], capture_output=True, text=True)
            self.assertEqual(done.stderr, "")

    def test_older_config(self):
        (self.hypr / "hyprland.conf").write_text("# mine\n")
        self.run_it(answers="n\n" + "y\n" * 9)
        self.assertEqual((self.hypr / "hyprland.conf").read_text(), f"# mine\n# unfold, the bar\nsource = {self.hypr}/unfold.conf\n")
        own = (self.hypr / "unfold.conf").read_text()
        self.assertRegex(own, f"(?m)^exec-once = dbus.*; qs -p '{ROOT}'$")
        self.assertIn(f"bindr = SUPER, SUPER_L, exec, qs -p '{ROOT}' ipc call launcher toggle\n", own)

    def test_leaves_it_alone_if_you_have_done_it_yourself(self):
        (self.hypr / "hyprland.lua").write_text('hl.exec_cmd("env UNFOLD_NAME=Sam qs -p ~/unfold")\n')
        self.assertIn("already starts with Hyprland", self.run_it(answers="n\n" + "y\n" * 9))
        self.assertFalse((self.hypr / "unfold.lua").exists())

    def test_takes_it_back_out_if_hyprland_complains(self):
        (self.hypr / "hyprland.lua").write_text("-- mine\n")
        self.fake("hyprctl", """case "$1" in configerrors) echo "old problem"; [ -e ~/.config/hypr/unfold.lua ] && echo "new problem";; esac; true""")
        said = self.run_it(answers="n\n" + "y\n" * 9)
        self.assertIn("new problem", said)
        self.assertNotIn("old problem", said)
        self.assertEqual((self.hypr / "hyprland.lua").read_text(), "-- mine\n")
        self.assertFalse((self.hypr / "unfold.lua").exists())

    def test_says_when_every_key_is_taken(self):
        (self.hypr / "hyprland.lua").write_text("-- mine\n")
        block = self.BINDS.replace("modmask: 64", "modmask: 65")
        self.fake("hyprctl", f"case \"$1\" in binds) printf '{self.BINDS}{block}';; esac")
        self.assertIn("no key for what you've copied", self.run_it(answers="n\n" + "y\n" * 9))
        own = (self.hypr / "unfold.lua").read_text()
        self.assertNotIn("launcher clipboard", own)
        self.assertIn("overview toggle", own)

    def test_spots_other_shells(self):
        self.fake("pgrep", 'case "$*" in *waybar) ;; *-a*) echo "123 qs -c noctalia-shell";; *) exit 1;; esac')
        self.assertIn("got waybar, Noctalia running", self.run_it())

    def test_packages(self):
        self.run_it(answers="2, 8\n")
        self.assertEqual((self.home / "pacman").read_text(), "-S --needed cava grim wl-clipboard\n")

    def test_stops_without_quickshell(self):
        (self.bin / "qs").unlink()
        self.assertIn("quickshell.org", self.run_it(fine=False))
        self.fake("qs", "echo Quickshell 0.2.1")
        self.assertIn("too old", self.run_it(fine=False))

    def test_undo_puts_everything_back(self):
        for app in ("kitty", "fish", "fastfetch"):
            self.fake(app, "")
        mine = {".config/hypr/hyprland.lua": "-- mine\n", ".config/kitty/kitty.conf": "font_size 12\n",
            ".config/fish/functions/fish_prompt.fish": "# mine\n", ".config/fastfetch/config.jsonc": "{}\n"}
        for name, text in mine.items():
            (self.home / name).parent.mkdir(parents=True, exist_ok=True)
            (self.home / name).write_text(text)
        self.run_it(answers="n\n" + "y\n" * 9)
        for name, text in mine.items():
            with self.subTest(file=name):
                self.assertNotEqual((self.home / name).read_text(), text, "it wasn't changed in the first place")
        self.run_it("undo", answers="y\n")
        after = self.everything()
        for name, text in mine.items():
            with self.subTest(file=name):
                self.assertEqual(after[name], text)
        self.assertNotIn(".config/hypr/unfold.lua", after)
        self.assertFalse((self.home / "open").exists(), "it's still open")


class Files(unittest.TestCase):
    def test_scripts_make_sense(self):
        for name in ("rescue", "setup", "extras/thunar/dress", "extras/thunar/setup", "extras/spotify/dress", "extras/spotify/setup"):
            with self.subTest(file=name):
                self.assertTrue(os.access(ROOT / name, os.X_OK), "can't be run")
                shell = "bash" if "bash" in read(name).split("\n")[0] else "sh"
                done = subprocess.run([shell, "-n", ROOT / name], capture_output=True, text=True)
                self.assertEqual(done.stderr, "")
        compile(read("extras/kitty/tab_bar.py"), "tab_bar.py", "exec")

    @unittest.skipUnless(shutil.which("fish"), "needs fish")
    def test_prompt_makes_sense(self):
        done = subprocess.run(["fish", "--no-execute", ROOT / "extras/fish/fish_prompt.fish"], capture_output=True, text=True)
        self.assertEqual(done.stderr, "")

    @unittest.skipUnless((ROOT / ".git").exists(), "needs git")
    def test_no_personal_wallpapers(self):
        listed = subprocess.run(["git", "-C", ROOT, "ls-files", "-z", "Wallpaper"], capture_output=True, text=True, check=True).stdout
        extra = {Path(name).name for name in listed.split("\0") if name}
        extra -= {name + end for name in ("Autumn", "Dusk", "Morning", "Night") for end in (".png", " live.mp4")}
        self.assertEqual(extra, set(), "these are only meant to be on your computer")

    def test_guide_links_go_somewhere(self):
        def headings(file):
            text = re.sub(r"^```.*?^```", "", file.read_text(), flags=re.M | re.S)
            return {re.sub(r"[^\w\- ]", "", line.lower()).strip().replace(" ", "-") for line in re.findall(r"^#+ (.+)$", text, re.M)}

        for page in [ROOT / "README.md", *(ROOT / "guide").glob("*.md")]:
            text = page.read_text()
            for link in re.findall(r"\]\(([^)\s]+)\)", text) + re.findall(r'(?:src|href|srcset)="([^"]+)"', text):
                if re.match(r"\w+:", link):
                    continue
                where, _, heading = link.partition("#")
                file = (page.parent / where.replace("%20", " ")).resolve() if where else page
                with self.subTest(page=page.name, link=link):
                    self.assertTrue(file.exists(), "nothing there")
                    if heading and file.suffix == ".md":
                        self.assertIn(heading, headings(file))


if __name__ == "__main__":
    unittest.main()
