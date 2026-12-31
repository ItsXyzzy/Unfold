pragma Singleton

import Quickshell
import Quickshell.Networking
import QtQuick

Singleton {
    id: root

    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var connected: (wifi?.networks.values ?? []).find(n => n.connected) ?? null

    // Yours first, then strongest. Strength is rounded, so rows don't keep swapping.
    readonly property var networks: [...(wifi?.networks.values ?? [])].filter(n => n.name).sort((a, b) => {
        return b.connected - a.connected || b.known - a.known || bars(b) - bars(a) || a.name.localeCompare(b.name);
    })

    function bars(network: var): int {
        return Math.max(1, Math.min(4, Math.ceil((network?.signalStrength ?? 0) * 4)));
    }
    function open(network: var): bool {
        return network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe;
    }
    function takesPassword(network: var): bool {
        return [WifiSecurityType.Sae, WifiSecurityType.Wpa2Psk, WifiSecurityType.WpaPsk].includes(network.security);
    }
    function toggle(): void {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    // The network being joined, until it works or doesn't
    property var joining: null
    property bool typed: false
    property bool wasKnown: false
    property bool started: false
    property int reason: -1

    signal joined(network: var)
    // `password` is true when a different password might fix it
    signal refused(network: var, password: bool, why: string)

    function join(network: var, password: string): void {
        joining = network;
        typed = password !== "";
        wasKnown = network.known;
        started = false;
        reason = -1;
        giveUp.restart();
        if (typed)
            network.connectWithPsk(password);
        else
            network.connect();
    }
    function forget(network: var): void {
        if (joining === network)
            stop();
        network.forget();
    }
    function stop(): void {
        joining = null;
        giveUp.stop();
        settle.stop();
    }

    function fail(): void {
        const network = joining;
        if (network === null)
            return;
        const failed = [ConnectionFailReason.NoSecrets, ConnectionFailReason.WifiClientDisconnected, ConnectionFailReason.WifiClientFailed, ConnectionFailReason.WifiAuthTimeout];
        const lost = reason === ConnectionFailReason.WifiNetworkLost;
        const password = takesPassword(network) && !lost && (typed || failed.includes(reason));
        stop();
        // A network is saved even when its password was wrong. Left there, it'd never be asked for again.
        if (typed && !wasKnown)
            network.forget();
        refused(network, password, lost ? "Out of range" : password ? "Wrong password" : "Couldn't join");
    }

    Connections {
        target: root.joining
        function onConnectedChanged(): void {
            const network = root.joining;
            if (!network?.connected)
                return;
            root.stop();
            root.joined(network);
        }
        function onStateChangingChanged(): void {
            if (root.joining.stateChanging) {
                root.started = true;
                settle.stop();
            } else if (root.started && !root.joining.connected) {
                settle.restart();
            }
        }
        function onConnectionFailed(reason: int): void {
            root.reason = reason;
            settle.restart();
        }
    }
    // It can pause between steps, so make sure it's really stopped
    Timer {
        id: settle
        interval: 900
        onTriggered: root.fail()
    }
    Timer {
        id: giveUp
        interval: 40000
        onTriggered: root.fail()
    }
}
