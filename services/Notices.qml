pragma Singleton

import Quickshell
import Quickshell.Services.Notifications
import QtQuick
import QtQml
import qs.core
import qs.launcher
import qs.parts

// Notifications. Only one shell can receive them at a time. If another one has them,
// this waits for it to quit. To leave them alone altogether, set `notifications` to
// false in Theme.qml, or run with UNFOLD_NOTIFY=0.
Singleton {
    id: root

    readonly property bool on: Theme.notifications
    property bool quiet: false

    readonly property var list: [...(server.object?.trackedNotifications.values ?? [])].reverse()

    // When each one arrived, by id
    property var times: ({})
    readonly property date now: clock.date

    signal arrived(notice: var)

    function age(notice: var): string {
        const then = times[notice?.id];
        const minutes = then ? Math.floor((now - then) / 60000) : 0;
        return minutes < 1 ? "now" : minutes < 60 ? `${minutes}m` : minutes < 1440 ? `${Math.floor(minutes / 60)}h` : `${Math.floor(minutes / 1440)}d`;
    }

    // Some apps send HTML whether you ask for it or not
    function plain(text: string): string {
        return text.replace(/<br\s*\/?>/gi, " ").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim();
    }

    // A file, or the name of an icon. Empty if there's no such icon.
    function iconUrl(name: string): string {
        if (name.startsWith("file:"))
            return name;
        return name === "" ? "" : name.startsWith("/") ? Wallpapers.url(name) : Quickshell.iconPath(name, true);
    }
    // The picture it came with, like a face or a screenshot
    function photo(notice: var): string {
        const image = notice?.image ?? "";
        const named = "image://icon/";
        if (!image.startsWith(named))
            return image;
        // Quickshell files these under icons, but only the ones with a whole path are pictures
        const path = image.slice(named.length);
        return path.startsWith("/") ? Wallpapers.url(path) : "";
    }
    function sender(notice: var): var {
        return (notice.desktopEntry ? DesktopEntries.byId(notice.desktopEntry) : null) ?? (notice.appName ? DesktopEntries.heuristicLookup(notice.appName) : null);
    }
    // The app's black icon, or null to use its own
    function mark(notice: var): var {
        if (!notice || !Marks.on)
            return null;
        const app = sender(notice);
        const found = app ? Marks.app(app) : Marks.find([notice.appName ?? ""], []);
        return found.logo || found.glyph ? found : null;
    }
    // The app's own icon: the one it sent, or the one in your launcher
    function icon(notice: var): string {
        if (!notice)
            return "";
        const sent = iconUrl(notice.appIcon ?? "");
        // Some send the picture as the icon too. Once is enough.
        if (sent !== "" && sent !== photo(notice))
            return sent;
        return iconUrl(sender(notice)?.icon ?? "");
    }

    // How long it stays out, in ms. Urgent ones wait for you.
    function stay(notice: var): int {
        if (notice.urgency === NotificationUrgency.Critical)
            return 0;
        const asked = notice.expireTimeout;
        const ms = asked > 100 ? asked : asked * 1000;
        return ms > 0 ? Math.max(3000, Math.min(15000, ms)) : 5000;
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    PersistentProperties {
        id: kept
        reloadableId: "unfold-notices"
        property alias quiet: root.quiet
    }

    Instantiator {
        id: server
        active: root.on

        delegate: NotificationServer {
            keepOnReload: true
            actionsSupported: true
            persistenceSupported: true
            imageSupported: true

            onNotification: notice => {
                notice.tracked = true;
                const times = Object.assign({}, root.times);
                times[notice.id] = new Date();
                root.times = times;
                if (!notice.lastGeneration && (!root.quiet || notice.urgency === NotificationUrgency.Critical))
                    root.arrived(notice);
            }
        }
    }
}
