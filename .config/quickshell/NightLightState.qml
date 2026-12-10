pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

/*
 * NightLightState.qml
 *
 * Reader/writer for hyprsunset, plus the gsettings theme-scheme switch that the
 * light/dark toggle in the quick panel uses.
 *
 * hyprsunset must be running for any of this to take effect. It is started
 * lazily on the first enable (and at shell start if `enabled` was persisted),
 * because it is a tiny process but not one we want eating an FD on a desktop
 * that never uses it. If the binary is missing, `available` stays false and
 * the panel tile explains itself instead of silently doing nothing.
 *
 * Theme mode: gsettings is the single source of truth everywhere else in the
 * dotfiles (matugen reads it in WallpaperState.qml), so the toggle does not
 * keep its own copy — it asks gsettings and reacts.
 */
Singleton {
    id: root

    // hyprsunset
    readonly property string binary: "hyprsunset"
    property bool enabled: false
    property int temperature: 4500
    property bool available: false
    property bool starting: false

    // Light/dark scheme, mirrored from gsettings.
    property bool darkMode: true
    property bool schemeChanging: false

    Component.onCompleted: root.probe()

    function probe() {
        which.running = true;
        schemeProbe.running = true;
        stateLoader.running = true;
    }

    // ── Persistence ───────────────────────────────────────────
    // The header promises restore-at-start, but nothing persisted or
    // restored enabled/temperature before: after a QS restart the daemon
    // kept running while the UI said Off/4500K, and re-enabling spawned a
    // second hyprsunset. Persist both and re-enable on startup.
    readonly property string stateFile: Quickshell.env("HOME")
        + "/.local/state/quickshell/nightlight.json"
    property bool stateLoaded: false
    property bool pendingRestore: false

    Process {
        id: stateLoader
        command: ["cat", root.stateFile]
        stdout: StdioCollector {
            onStreamFinished: root.parseState(text)
        }
    }

    function parseState(text) {
        var raw = String(text || "").trim();
        if (raw !== "") {
            try {
                var data = JSON.parse(raw);
                if (typeof data.temperature === "number")
                    root.temperature = Math.max(1000, Math.min(10000, data.temperature));
                root.pendingRestore = data.enabled === true;
            } catch (e) {
                console.warn("nightlight: ignoring invalid state file", e);
            }
        }
        root.stateLoaded = true;
        root.maybeRestore();
    }

    function maybeRestore() {
        if (root.stateLoaded && root.available && root.pendingRestore && !root.enabled) {
            root.pendingRestore = false;
            root.enable();
        }
    }

    Timer {
        id: saveTimer
        interval: 250
        onTriggered: root.writeState()
    }

    function saveSoon() { saveTimer.restart(); }

    Process {
        id: stateSaver
    }

    function writeState() {
        if (stateSaver.running) {
            saveTimer.restart();
            return;
        }
        var payload = JSON.stringify({
            enabled: root.enabled,
            temperature: Math.round(root.temperature)
        });
        var dir = root.stateFile.slice(0, root.stateFile.lastIndexOf("/"));
        stateSaver.command = ["sh", "-c",
            "mkdir -p '" + dir + "' && printf '%s' '" + payload.replace(/'/g, "'\\''")
            + "' > '" + root.stateFile + ".tmp' && mv '" + root.stateFile + ".tmp' '"
            + root.stateFile + "'"];
        stateSaver.running = true;
    }

    Process {
        id: which
        command: ["sh", "-c", "command -v " + root.binary]
        stdout: StdioCollector {
            onStreamFinished: {
                root.available = text.trim() !== ""
                root.maybeRestore()
            }
        }
    }

    Process {
        id: schemeProbe
        command: ["gsettings", "get", "org.gnome.desktop.interface", "color-scheme"]
        stdout: StdioCollector {
            onStreamFinished: root.darkMode = text.indexOf("dark") >= 0
        }
    }

    // ── hyprsunset control ────────────────────────────────────
    function toggle() { root.enabled ? disable() : enable(); }

    function enable() {
        if (!root.available) return;
        root.enabled = true;
        root.saveSoon();
        if (root.starting) return;
        root.starting = true;
        starter.running = true;
        // Re-apply the stored temperature once the daemon socket exists.
        applyTimer.restart();
    }

    function disable() {
        root.enabled = false;
        root.saveSoon();
        stopper.running = true;
        root.starting = false;
    }

    Process {
        id: starter
        command: ["sh", "-c",
            "hyprsunset --temperature " + Math.round(root.temperature) + " >/dev/null 2>&1 &"]
        onExited: root.starting = false
    }

    Process {
        id: stopper
        command: ["pkill", "-x", root.binary]
    }

    // hyprctl talks to hyprsunset's command socket; give it a moment to bind.
    Timer {
        id: applyTimer
        interval: 250
        onTriggered: root.pushTemperature()
    }

    // Slider drags call setTemperature() continuously; writing to the
    // shared Process each tick dropped/reordered writes (command changes
    // on a running Process are ignored), ending on a stale temperature.
    // Debounce, and never touch the Process while it is running.
    Timer {
        id: pushDebounce
        interval: 120
        onTriggered: root.pushTemperature()
    }

    function setTemperature(kelvin) {
        root.temperature = Math.max(1000, Math.min(10000, kelvin));
        root.saveSoon();
        if (root.enabled) pushDebounce.restart();
    }

    function pushTemperature() {
        if (temperatureWriter.running) {
            pushDebounce.restart();
            return;
        }
        temperatureWriter.command = ["sh", "-c",
            "hyprctl hyprsunset temperature " + Math.round(root.temperature) + " 2>/dev/null || true"];
        temperatureWriter.running = true;
    }

    Process {
        id: temperatureWriter
    }

    // ── Light/dark scheme ─────────────────────────────────────
    // Same semantics as ~/.local/bin/theme-chnage.sh: flip the scheme, then
    // matugen re-themes everything and Hyprland reloads its accent colour. We
    // call the script so there is exactly one implementation of that logic.
    function toggleScheme() {
        if (root.schemeChanging) return;
        root.schemeChanging = true;
        schemeWriter.command = ["sh", "-c",
            "~/.local/bin/theme-chnage.sh " + (root.darkMode ? "light" : "dark")];
        schemeWriter.running = true;
    }

    Process {
        id: schemeWriter
        onExited: {
            root.schemeChanging = false;
            schemeProbe.running = true;
            // The wallpaper follows the scheme; re-read it for the background
            // layer and the settings panel's thumbnail.
            WallpaperState.syncSchemeWallpaper();
        }
    }
}