pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

/*
 * OsdState.qml
 *
 * Shared state for the top-centre OSD stack. AudioModule syncs every Pipewire
 * volume/mute change into this (including media keys and pavucontrol), and
 * separate helpers push keyboard state; OsdWindow renders whatever is active.
 *
 * Volume and media share one "slot" (they never both need to be up), while
 * keyboard indicators (caps lock, layout) get their own compact pill so a
 * volume change cannot hide a "CAPS LOCK ON" cue for the wrong reason.
 */
Singleton {
    id: root

    // ── Volume ────────────────────────────────────────────────
    property real volume: 0
    property bool muted: false
    property bool active: false

    // ── Media ─────────────────────────────────────────────────
    // Auto-popup is OFF: the MPRIS pill already shows the track, and a popup
    // on every video start is noise. Flip to true to get the OSD back.
    property bool mediaOsd: false
    property string mediaTitle: ""
    property string mediaArtist: ""
    property bool mediaPlaying: false
    property bool mediaActive: false

    // ── Keyboard indicators ───────────────────────────────────
    property bool capsLock: false
    property string layoutName: ""
    property bool keyboardActive: false
    property string keyboardGlyph: ""

    function sync(v, m) {
        root.volume = v;
        root.muted = m;
        root.ping();
    }

    function ping() {
        root.active = true;
        hideTimer.restart();
    }

    function media(title, artist, playing) {
        if (!root.mediaOsd) return;
        root.mediaTitle = title;
        root.mediaArtist = artist;
        // Accept a bool, but never a non-empty string like "Paused" (truthy).
        root.mediaPlaying = playing === true || playing === "Playing";
        root.mediaActive = true;
        mediaHideTimer.restart();
    }

    // Called by the Hyprland event bridge when caps_lock fires.
    function setCapsLock(on) {
        if (root.capsLock === on) return;
        root.capsLock = on;
        if (on) {
            root.keyboardGlyph = "󰪛  CAPS LOCK";
            root.keyboardActive = true;
        } else if (root.layoutName === "") {
            root.keyboardActive = false;
        }
        keyboardTimer.restart();
    }

    function flashLayout(name) {
        root.layoutName = name;
        root.keyboardGlyph = "󰌌  " + name;
        root.keyboardActive = true;
        keyboardTimer.restart();
    }

    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: root.active = false
    }

    Timer {
        id: mediaHideTimer
        interval: 2200
        onTriggered: root.mediaActive = false
    }

    Timer {
        id: keyboardTimer
        interval: 1800
        onTriggered: {
            if (root.capsLock) {
                root.keyboardGlyph = "󰪛  CAPS LOCK";
            } else {
                root.keyboardActive = false;
                root.keyboardGlyph = "";
            }
        }
    }

    // ── Hyprland event bridge ─────────────────────────────────
    // `caps_lock` carries "on"/"off"; `activelayout` carries
    // "<keyboard>,<layout name>" on every layout switch (and once per
    // keyboard at startup — those are ignored until the layout actually
    // differs from the memorised one).
    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "caps_lock") {
                root.setCapsLock(event.data.trim() === "on");
            } else if (event.name === "activelayout") {
                var parts = event.data.split(",");
                var name = parts.length > 1 ? parts[1].trim() : "";
                if (name !== "" && name !== root.layoutName && root.layoutName !== "") {
                    root.flashLayout(name);
                }
                root.layoutName = name;
            }
        }
    }
}