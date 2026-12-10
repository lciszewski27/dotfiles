pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

/*
 * ShellPrefs.qml
 *
 * Persistent shell preferences: which bar widgets are shown and whether the
 * settings panel is open. Saved to settings.json next to shell.qml (same
 * write-with-sh pattern as WallpaperState's wallpaper.conf) and read back
 * on startup. The panel (PrefsPanel.qml) flips these properties; shell.qml
 * gates each bar module behind its `show*` flag with a Loader, so toggling
 * takes effect immediately and survives restarts.
 */
Singleton {
    id: root

    property bool open: false
    // Current settings page (0 Appearance, 1 Desktop, 2 Bar widgets,
    // 3 System, 4 Session). Owned here so IPC/scripts can open the panel
    // on a specific page.
    property int page: 0

    // Visible rows in the launcher result list.
    property int launcherRows: 8

    readonly property string file: Quickshell.env("HOME") + "/.config/quickshell/settings.json"
    property bool ready: false

    // ── Bar widgets ────────────────────────────────────────────
    property bool showQuick: true
    property bool showUpdates: true
    property bool showMedia: true
    property bool showTray: true
    property bool showCountdown: true
    property bool showWeather: true
    property bool showBattery: true
    property bool showDisk: true
    property bool showBluetooth: true
    property bool showAudio: true
    property bool showNetwork: true
    property bool showBell: true
    property bool showClock: true

    // Widget order within the left/right bar groups (keys, see widgetKeys).
    property var leftOrder: ["quick", "updates", "media"]
    property var rightOrder: ["tray", "countdown", "weather", "battery",
        "disk", "bluetooth", "audio", "network", "bell", "clock"]
    readonly property var widgetKeys: ["quick", "updates", "media", "tray",
        "countdown", "weather", "battery", "disk", "bluetooth", "audio",
        "network", "bell", "clock"]

    // Bar geometry.
    property int barSpacing: 10
    property int traySpacing: 9

    // Countdown widget (CountdownModule binds these).
    property string countdownTarget: "2027-05-04 09:00"
    property string countdownIcon: "󱆀"
    property string countdownTitle: "Matura"
    property string countdownFormat: "{total-d}d"
    // The title is only shown on the pill when enabled (it costs bar width);
    // otherwise the pill is just icon + remaining time.
    property bool showCountdownTitle: false

    onShowQuickChanged: root.saveSoon()
    onShowUpdatesChanged: root.saveSoon()
    onShowMediaChanged: root.saveSoon()
    onShowTrayChanged: root.saveSoon()
    onShowCountdownChanged: root.saveSoon()
    onShowWeatherChanged: root.saveSoon()
    onShowBatteryChanged: root.saveSoon()
    onShowDiskChanged: root.saveSoon()
    onShowBluetoothChanged: root.saveSoon()
    onShowAudioChanged: root.saveSoon()
    onShowNetworkChanged: root.saveSoon()
    onShowBellChanged: root.saveSoon()
    onShowClockChanged: root.saveSoon()
    onLauncherRowsChanged: root.saveSoon()
    onLeftOrderChanged: root.saveSoon()
    onRightOrderChanged: root.saveSoon()
    onBarSpacingChanged: root.saveSoon()
    onTraySpacingChanged: root.saveSoon()
    onCountdownTargetChanged: root.saveSoon()
    onCountdownIconChanged: root.saveSoon()
    onCountdownTitleChanged: root.saveSoon()
    onCountdownFormatChanged: root.saveSoon()
    onShowCountdownTitleChanged: root.saveSoon()

    function togglePanel() { root.open = !root.open; }
    function showPanel() { root.open = true; }
    function closePanel() { root.open = false; }

    // "countdown" -> "showCountdown" (the ShellPrefs toggle for a widget key).
    function prefKeyFor(key) {
        return "show" + key.charAt(0).toUpperCase() + key.slice(1);
    }

    // Keep known keys in saved order, drop unknowns/duplicates, append any
    // missing widgets (e.g. newly added ones) at the end of their group.
    // Keys are validated against *this group's* fallback set, not the
    // global widgetKeys: a key saved in the wrong group must be dropped
    // there, or the same module ends up instantiated in both bar groups.
    function sanitizeOrder(input, fallback) {
        var out = [];
        var seen = {};
        if (input instanceof Array) {
            for (var i = 0; i < input.length; i++) {
                var key = String(input[i]);
                if (fallback.indexOf(key) >= 0 && !seen[key]) {
                    seen[key] = true;
                    out.push(key);
                }
            }
        }
        for (var j = 0; j < fallback.length; j++) {
            if (!seen[fallback[j]]) out.push(fallback[j]);
        }
        return out;
    }

    // Move a widget one step within its own bar group (-1 up/left, +1 down/right).
    function moveWidget(key, dir) {
        var isLeft = root.leftOrder.indexOf(key) >= 0;
        var arr = (isLeft ? root.leftOrder : root.rightOrder).slice(0);
        var i = arr.indexOf(key);
        var j = i + dir;
        if (i < 0 || j < 0 || j >= arr.length) return;
        var tmp = arr[i];
        arr[i] = arr[j];
        arr[j] = tmp;
        if (isLeft) root.leftOrder = arr;
        else root.rightOrder = arr;
    }

    function enabledWidgetCount() {
        var n = 0;
        var keys = ["showQuick", "showUpdates", "showMedia", "showTray",
            "showCountdown", "showWeather", "showBattery", "showDisk",
            "showBluetooth", "showAudio", "showNetwork", "showBell", "showClock"];
        for (var i = 0; i < keys.length; i++) if (root[keys[i]]) n++;
        return n + " / " + keys.length;
    }

    /* ── Persistence ──────────────────────────────────────────── */

    Timer {
        id: saveTimer
        interval: 250
        onTriggered: root.writeSettings()
    }

    function saveSoon() {
        if (!root.ready) return;
        saveTimer.restart();
    }

    Process {
        id: saver
    }

    function writeSettings() {
        // Reassigning command on a running Process is a no-op in
        // Quickshell and running=true does not restart it; retry via the
        // debounce timer once the previous write has finished.
        if (saver.running) {
            saveTimer.restart();
            return;
        }
        var data = {
            showQuick: root.showQuick,
            showUpdates: root.showUpdates,
            showMedia: root.showMedia,
            showTray: root.showTray,
            showCountdown: root.showCountdown,
            showWeather: root.showWeather,
            showBattery: root.showBattery,
            showDisk: root.showDisk,
            showBluetooth: root.showBluetooth,
            showAudio: root.showAudio,
            showNetwork: root.showNetwork,
            showBell: root.showBell,
            showClock: root.showClock,
            launcherRows: root.launcherRows,
            leftOrder: root.leftOrder,
            rightOrder: root.rightOrder,
            barSpacing: root.barSpacing,
            traySpacing: root.traySpacing,
            countdownTarget: root.countdownTarget,
            countdownIcon: root.countdownIcon,
            countdownTitle: root.countdownTitle,
            countdownFormat: root.countdownFormat,
            showCountdownTitle: root.showCountdownTitle
        };
        // Write-then-rename: a bare `>` would truncate settings.json before
        // writing, so a crash/kill mid-write silently resets every pref.
        saver.command = ["sh", "-c",
            "printf '%s' '" + JSON.stringify(data).replace(/'/g, "'\\''")
            + "' > '" + root.file + ".tmp' && mv '" + root.file + ".tmp' '"
            + root.file + "'"];
        saver.running = true;
    }

    Process {
        id: loader
        command: ["cat", root.file]
        stdout: StdioCollector {
            onStreamFinished: root.parseSettings(text)
        }
    }

    function loadSettings() {
        loader.running = true;
    }

    function parseSettings(text) {
        var raw = String(text || "").trim();
        root.ready = false;
        if (raw !== "") {
            try {
                var data = JSON.parse(raw);
                var keys = ["showQuick", "showUpdates", "showMedia", "showTray",
                    "showCountdown", "showWeather", "showBattery", "showDisk",
                    "showBluetooth", "showAudio", "showNetwork", "showBell",
                    "showClock"];
                for (var i = 0; i < keys.length; i++) {
                    if (data[keys[i]] !== undefined) root[keys[i]] = !!data[keys[i]];
                }
                if (data.launcherRows !== undefined) {
                    root.launcherRows = Math.max(4, Math.min(12,
                        parseInt(data.launcherRows) || 8));
                }
                if (data.barSpacing !== undefined) {
                    root.barSpacing = Math.max(0, Math.min(24,
                        parseInt(data.barSpacing) || 0));
                }
                if (data.traySpacing !== undefined) {
                    root.traySpacing = Math.max(0, Math.min(24,
                        parseInt(data.traySpacing) || 0));
                }
                ["countdownTarget", "countdownIcon", "countdownTitle",
                 "countdownFormat"].forEach(function(key) {
                    if (typeof data[key] === "string") root[key] = data[key];
                });
                if (data.showCountdownTitle !== undefined) {
                    root.showCountdownTitle = !!data.showCountdownTitle;
                }
                root.leftOrder = root.sanitizeOrder(data.leftOrder,
                    ["quick", "updates", "media"]);
                root.rightOrder = root.sanitizeOrder(data.rightOrder,
                    ["tray", "countdown", "weather", "battery", "disk",
                     "bluetooth", "audio", "network", "bell", "clock"]);
            } catch (e) {
                console.warn("shellprefs: ignoring invalid settings.json", e);
            }
        }
        root.ready = true;
    }

    Component.onCompleted: root.loadSettings()
}
