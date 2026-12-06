pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

/*
 * PowerState.qml
 *
 * Single source of truth for the quickshell session overlay (replaces wlogout)
 * and for the suspend action used by the bar, the quick panel and idle.
 *
 * Actions use loginctl/systemctl directly. Ordering matters for sleep: the lock
 * surface has to *appear* before the machine suspends, otherwise the login
 * manager can be greeted with an unlocked session on resume. So suspend waits
 * for `lock.secure` (the compositor's confirmation that a lock surface is
 * mapped) before calling systemctl.
 */
Singleton {
    id: root

    property bool open: false
    property string pendingAction: ""

    function toggle() { root.open = !root.open; }

    function run(action) {
        root.open = false;
        if (action === "lock") {
            LockState.lock();
        } else if (action === "logout") {
            // Give the session manager a beat to notice, so the shell isn't
            // killed mid-write of its own state.
            Quickshell.execDetached(["sh", "-c", "sleep 0.2; loginctl kill-session $XDG_SESSION_ID"]);
        } else if (action === "sleep") {
            root.sleep();
        } else if (action === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"]);
        } else if (action === "shutdown") {
            Quickshell.execDetached(["systemctl", "poweroff"]);
        }
    }

    // Lock first, then suspend only once the lock is actually secure.
    function sleep() {
        if (LockState.locked) {
            root.externalSleep();
            return;
        }
        root.pendingAction = "sleep";
        LockState.lock();
    }

    function externalSleep() {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    // Once the lock surface reports secure, run the deferred action. A short
    // fallback fires if the compositor never confirms (e.g. no lock support in
    // the session), so the user's Suspend click can't silently do nothing.
    Connections {
        target: LockState
        function onSecureChanged() {
            if (root.pendingAction === "sleep" && LockState.secure) {
                root.pendingAction = "";
                root.externalSleep();
            }
        }
    }

    Timer {
        id: sleepFallback
        interval: 1500
        running: root.pendingAction === "sleep"
        onTriggered: {
            if (root.pendingAction !== "sleep") return;
            root.pendingAction = "";
            if (LockState.locked) root.externalSleep();
        }
    }
}