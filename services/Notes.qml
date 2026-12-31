pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Your notes. Each one's a Markdown file, so anything else can open them too.
Singleton {
    id: root

    readonly property string folder: Theme.notes || `${Quickshell.env("HOME")}/Documents/Notes`
    // Anything bigger than this opens in its own app instead
    readonly property int most: 20000

    // Newest first. `key` stays the same for as long as unfold's running, even if the file gets a new name.
    property var list: []
    readonly property var keys: list.map(note => note.key)
    function find(key: string): var {
        return list.find(note => note.key === key) ?? null;
    }

    // Someone wants the notes open
    signal asked
    IpcHandler {
        target: "notes"
        function open(): void {
            root.asked();
        }
        function add(text: string): void {
            root.add(text);
        }
    }

    // One thing at a time, so a save can't overtake the one before it
    property var jobs: []
    property var job: null
    function queue(next: var): void {
        jobs = [...jobs, next];
        if (!job)
            Qt.callLater(step);
    }
    function step(): void {
        if (job || jobs.length === 0)
            return;
        job = jobs[0];
        jobs = jobs.slice(1);
        const command = job.command();
        if (!command) {
            job = null;
            Qt.callLater(step);
            return;
        }
        working.command = command;
        working.running = true;
    }
    Process {
        id: working
        stdout: StdioCollector { id: said }
        onExited: code => {
            const done = root.job;
            root.job = null;
            done?.after?.(said.text, code);
            Qt.callLater(root.step);
        }
    }

    // ---- Reading

    readonly property string reading: `
        cd "$1" 2>/dev/null || exit 0
        ls -t -- *.md 2>/dev/null | head -n 80 | while IFS= read -r file; do
            [ -f "./$file" ] && [ -r "./$file" ] || continue
            size=$(wc -c < "./$file")
            printf '\\036%s\\037%s\\037%s\\037' "$file" "$(stat -L -c %.9Y -- "./$file")" "$size"
            if [ "$size" -le "$2" ]; then cat -- "./$file"; else head -c 600 -- "./$file"; fi
        done`

    // The one you're typing in, which isn't changed under you
    property string held: ""

    function refresh(): void {
        if (jobs.some(one => one.kind === "read"))
            return;
        queue({
            kind: "read",
            command: () => ["sh", "-c", reading, "sh", folder, String(most)],
            after: (text, code) => {
                if (code === 0)
                    read(text);
            }
        });
    }
    function unsaved(note: var): bool {
        return jobs.some(one => one.kind === "save" && one.key === note.key);
    }
    property int made: 0
    function read(text: string): void {
        const old = list;
        const next = text.split("\x1e").slice(1).map(part => {
            const [file, when, size] = part.split("\x1f", 3);
            const words = part.slice(file.length + when.length + size.length + 3);
            const before = old.find(note => note.file === file);
            if (before && (before.when === when || before.key === held || unsaved(before)))
                return before;
            return dress({ key: before?.key ?? `note${++made}`, file, when, text: words, big: Number(size) > most });
        });
        // Ones that are still waiting to be saved
        const waiting = old.filter(note => !next.includes(note) && (note.file === "" || note.key === held || unsaved(note)));
        list = [...waiting, ...next];
    }

    // ---- Writing. If the file's been changed by something else since it was read, yours is saved next to it.

    readonly property string writing: `
        mkdir -p -- "$1" && cd -- "$1" || exit 1
        file=$2
        fresh=
        if [ -z "$3" ]; then fresh=1
        elif [ -e "./$file" ] && [ "$(stat -L -c %.9Y -- "./$file")" != "$3" ]; then fresh=1; fi
        if [ -n "$fresh" ]; then
            base=\${file%.md}
            n=2
            while [ -e "./$file" ]; do file="$base $n.md"; n=$((n + 1)); done
        fi
        target="./$file"
        [ -L "$target" ] && target=$(readlink -f -- "$target")
        part="./.unfold-note.$$"
        printf '%s' "$4" > "$part" && mv -f -- "$part" "$target" || { rm -f -- "$part"; exit 1; }
        printf '%s\\037%s' "$file" "$(stat -L -c %.9Y -- "./$file")"`

    function save(key: string): void {
        if (jobs.some(one => one.kind === "save" && one.key === key))
            return; // it'll use the newest words when its turn comes
        queue({
            kind: "save", key,
            command: () => {
                const note = find(key);
                return note ? ["sh", "-c", writing, "sh", folder, note.file || fileFor(note.text), note.file === "" ? "" : note.when, note.text] : null;
            },
            after: (text, code) => {
                if (code !== 0)
                    return console.warn("Couldn't save a note in", folder);
                const [file, when] = text.split("\x1f");
                list = list.map(note => note.key === key ? Object.assign({}, note, { file, when }) : note);
            }
        });
    }

    // Changes the words, and saves
    function put(key: string, text: string): void {
        const note = find(key);
        if (!note || note.big || note.text === text)
            return;
        list = list.map(one => one === note ? dress(Object.assign({}, note, { text })) : one);
        save(key);
    }
    function add(text: string): string {
        const words = text.trim();
        if (words === "")
            return "";
        const key = `note${++made}`;
        list = [dress({ key, file: "", when: "", text: words, big: false }), ...list];
        save(key);
        return key;
    }
    function tick(key: string, line: int): void {
        const note = find(key);
        if (!note)
            return;
        const lines = note.text.split("\n");
        lines[line] = lines[line].replace(/\[([ xX])\]/, (all, mark) => mark === " " ? "[x]" : "[ ]");
        put(key, lines.join("\n"));
    }

    // Goes in the bin, so you can get it back
    readonly property string binning: `
        cd -- "$1" || exit 1
        gio trash -- "./$2" 2>/dev/null || { mkdir -p .trash && mv -- "./$2" ".trash/$(date +%s) $2"; }`
    function bin(key: string): void {
        queue({
            kind: "bin",
            command: () => {
                const file = find(key)?.file ?? "";
                list = list.filter(note => note.key !== key);
                return file === "" ? null : ["sh", "-c", binning, "sh", folder, file];
            }
        });
    }
    function openFile(note: var): void {
        Quickshell.execDetached(["xdg-open", `${folder}/${note.file}`]);
    }

    // A file name from the first line
    function fileFor(text: string): string {
        const line = text.split("\n").map(one => one.replace(/^#{1,6}\s+/, "").replace(/^\s*[-*+] (\[.\] )?/, "").trim()).find(one => one !== "") ?? "";
        return `${tidy(line) || "Note"}.md`;
    }
    function tidy(line: string): string {
        const clean = line.replace(/^https?:\/\/(www\.)?/, "").replace(/[\/\\:*?"<>|#^\[\]\x00-\x1f]/g, " ").replace(/\s+/g, " ").trim().replace(/^\.+/, "").trim();
        return clean.length <= 60 ? clean : clean.slice(0, 60).replace(/\s+\S*$/, "");
    }

    // Whether a file's named after this line, maybe with a number on the end
    function matches(line: string, file: string): bool {
        const [clean, name] = [tidy(line), file.replace(/\.md$/, "")];
        return clean === name || clean === name.replace(/ \d+$/, "");
    }

    // ---- Working out what's in one

    function dress(note: var): var {
        const name = note.file.replace(/\.md$/, "");
        const lines = note.text.split("\n");
        const first = lines[0] ?? "";
        const heading = /^(#{1,6}\s+)(.*)$/.exec(first);
        const alone = lines.slice(1).every(line => line.trim() === "");
        const plain = first.trim() !== "" && first !== "---" && !/^\s*[-*+] /.test(first);
        // `mark` is what comes before the title in the file, or null if the title's only in the file's name
        let mark = null;
        let title = name;
        if (heading)
            [mark, title] = [heading[1], heading[2]];
        else if (plain && (note.file === "" || alone || matches(first, note.file)))
            [mark, title] = ["", first];
        const body = mark === null ? note.text : lines.slice(1).join("\n");

        const ticks = [];
        lines.forEach((line, at) => {
            const box = /^\s*[-*+] \[([ xX])\] ?(.*)$/.exec(line);
            if (box)
                ticks.push({ at, done: box[1] !== " ", words: bare(box[2]) });
        });
        const link = alone ? /^https?:\/\/(?:www\.)?([^\/\s]+)(\/\S*)?$/.exec(first.trim()) : null;
        return Object.assign(note, {
            mark, title, body, ticks,
            // A list with no title gets its name from the first box, which doesn't need saying twice
            named: mark !== null || ticks.length === 0 || !matches(ticks[0].words, note.file),
            done: ticks.filter(tick => tick.done).length,
            link: link ? { site: link[1], path: (link[2] ?? "").replace(/^\/|\/$/g, ""), to: first.trim() } : null,
            words: body.replace(/^---\n[\s\S]*?\n---\n/, "").split("\n").map(bare).join("\n").replace(/\n{2,}/g, "\n").trim()
        });
    }
    // Markdown, without the marks
    function bare(line: string): string {
        return line.replace(/^\s*[-*+] \[[ xX]\] ?/, "").replace(/^#{1,6}\s+/, "").replace(/^\s*[-*+] /, "• ").replace(/(\*\*|__|`)/g, "").replace(/\[([^\]]+)\]\([^)]*\)/g, "$1");
    }

    // A colour each. It's kept while unfold's running, and the ones next to each other don't match.
    property var worn: ({})
    readonly property var paints: ["yellow", "pink", "blue", "violet", "green", "orange", "white"]
    function paint(key: string): color {
        return Theme[worn[key] ?? "yellow"];
    }
    onKeysChanged: {
        const next = {};
        let recent = [];
        list.forEach((note, place) => {
            let hue = worn[note.key];
            if (!hue) {
                let at = 0;
                for (const c of note.title)
                    at = (at * 31 + c.charCodeAt(0)) % 9973;
                const near = [...recent, ...list.slice(place + 1, place + 4).map(one => worn[one.key])];
                const free = paints.filter(one => !near.includes(one));
                hue = free[at % free.length];
            }
            next[note.key] = hue;
            recent = [...recent, hue].slice(-3);
        });
        worn = next;
    }

    Component.onCompleted: refresh()
}
