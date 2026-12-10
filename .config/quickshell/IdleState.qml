pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland._IdleNotify

/*
 * IdleState.qml
 *
 * The session's idle policy, replacing hypridle (which is not installed).
 *
 * Three stages, chained off one IdleMonitor:
 *
 *   dim      after `dimMinutes`      — translucent black overlay, any input
 *                                       wakes it instantly (no lock, no DPMS)
 *   lock     after `lockMinutes`     — engages the PAM lockscreen
 *   dpms     after `dpmsMinutes`     — turns the monitor off (still locked)
 *
 * The monitor respects inhibitors, so a video call or a full-screen player
 * keeps the screen awake without a second mechanism. A fullscreen window is
 * also treated as an inhibitor (Hyprland exposes hasFullscreen per workspace),
 * because many players do not take an idle-inhibit lock.
 *
 * DPMS-off is deliberate about resume: moving the mouse or pressing a key
 * turns the panel back on (misc:key_press_enables_dpms / mouse in
 * Hyprland), and the lockscreen is still up when it does, so nothing
 * sensitive is ever shown without a password.
 *
 * Tunables live here, not in a separate config file, so the flow is one
 * readable block.
 */
Singleton {
    id: root

    property int dimMinutes: 5
    property int lockMinutes: 10
    property int dpmsMinutes: 20
    property bool enabled: true

    // True while the dim overlay should be drawn.
    property bool dimmed: false

    // Fullscreen anything keeps the session "busy" (see header).
    readonly property bool fullscreenBusy: {
        var ws = Hyprland.workspaces.values;
        for (var i = 0; i < ws.length; i++) {
            if (ws[i].hasFullscreen) return true;
        }
        return false;
    }

    // One IdleMonitor at the *shortest* timeout drives all three stages: once it
    // reports idle, plain Timers chain dim → lock → DPMS, which keeps the
    // three timeouts ordered by construction and means an input wakes the
    // whole chain at once.
    IdleMonitor {
        id: idle
        // fullscreenBusy was computed but never consulted, so a fullscreen
        // video still dimmed/locked on schedule.
        enabled: root.enabled && !root.fullscreenBusy
        timeout: root.dimMinutes * 60
        respectInhibitors: true

        // `isIdle` is a property, not a signal; watch it.
        onIsIdleChanged: {
            if (!idle.isIdle) root.wake();
        }
        Component.onCompleted: if (idle.isIdle) Qt.callLater(root.alignIdle)
    }

    // After the dim timeout the overlay shows; from there, count down to lock
    // and then to DPMS in one Timer chain so an input resets all of it.
    property int stage: 0   // 0 = awake, 1 = dimmed, 2 = locked, 3 = dpms off

    function dim() {
        if (root.dimmed) return;
        root.dimmed = true;
        root.stage = 1;
        lockStage.restart();
    }

    function beginLock() {
        if (LockState.locked) return;
        LockState.lock();
        root.dimmed = false;
        root.stage = 2;
        dpmsStage.restart();
    }

    function powerOff() {
        root.stage = 3;
        // Same Lua-dispatcher split as Workspaces/Overview: the hl.dsp form
        // is a syntax error on a non-Lua Hyprland config.
        if (Hyprland.usingLua) {
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"off\" })"]);
        } else {
            Quickshell.execDetached(["hyprctl", "dispatch", "dpms off"]);
        }
    }

    function wake() {
        root.dimmed = false;
        // Always back to stage 0 — the old code faked stage=2 while locked
        // and nothing ever reset it on unlock, so after the first
        // lock→unlock the idle chain never dimmed/locked again.
        root.stage = 0;
        lockStage.stop();
        dpmsStage.stop();
    }

    Timer {
        id: lockStage
        interval: Math.max(1, root.lockMinutes - root.dimMinutes) * 60 * 1000
        onTriggered: root.beginLock()
    }

    Timer {
        id: dpmsStage
        interval: Math.max(1, root.dpmsMinutes - root.lockMinutes) * 60 * 1000
        onTriggered: root.powerOff()
    }

    // ── Transition glue ───────────────────────────────────────
    // `isIdle` flipping true starts the chain; flipping false resets it.
    // Wired twice (property watch + Connections) so a missed notify cannot
    // wedge the session in "dimmed"; both paths are idempotent.
    Connections {
        target: idle
        function onIsIdleChanged() { root.alignIdle(); }
    }

    function alignIdle() {
        if (!root.enabled || root.fullscreenBusy) {
            root.wake();
            return;
        }
        if (idle.isIdle) {
            if (LockState.locked) {
                // Already on the lockscreen: skip dim, just re-arm DPMS-off
                // (input stopped the chain, but the user may stay idle here).
                if (root.stage !== 2 && root.stage !== 3) {
                    root.stage = 2;
                    dpmsStage.restart();
                }
            } else if (root.stage === 0) {
                root.dim();
            }
        } else {
            root.wake();
        }
    }

    // Unlocking must reset the chain: after a successful PAM auth the next
    // idle period has to dim/lock again from stage 0.
    Connections {
        target: LockState
        function onLockedChanged() {
            if (!LockState.locked) root.alignIdle();
        }
    }
}