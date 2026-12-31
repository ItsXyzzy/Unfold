pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property var outputs: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var apps: Pipewire.nodes.values.filter(n => n.audio && n.isSink && n.isStream)

    function level(node: var): real {
        return node?.audio?.volume ?? 0;
    }

    function muted(node: var): bool {
        return node?.audio?.muted ?? false;
    }

    function setLevel(node: var, value: real): void {
        if (!node?.audio || !node.ready)
            return;
        node.audio.volume = Math.max(0, Math.min(1, value));
        if (value > 0)
            node.audio.muted = false;
    }

    function toggleMute(node: var): void {
        if (node?.audio && node.ready)
            node.audio.muted = !node.audio.muted;
    }

    function setOutput(node: var): void {
        Pipewire.preferredDefaultAudioSink = node;
    }

    function outputName(node: var): string {
        const full = node?.description || node?.nickname || node?.name || "Output";
        // "Ryzen HD Audio Controller Speaker" -> "Ryzen Speaker"
        const short = full.replace(/\b(HD|High Definition|Audio|Controller|Analog|Digital|Stereo)\b/gi, "").replace(/\s+/g, " ").trim();
        return short || full;
    }

    function appName(node: var): string {
        return node?.properties?.["application.name"] || node?.description || node?.name || "App";
    }

    // Volumes only work on nodes that are being tracked
    PwObjectTracker {
        objects: [...root.outputs, ...root.apps]
    }
}
