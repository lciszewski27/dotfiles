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
        if (LockState.locked && LockState.secure) {
            root.externalSleep();
            return;
        }
        // Locked-but-not-yet-secure (surface not mapped yet): wait for the
        // secure confirmation below instead of suspending under an
        // about-to-appear lockscreen.
        root.pendingAction = "sleep";
        root.sleepFallbackTries = 0;
        if (!LockState.locked) LockState.lock();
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

    property int sleepFallbackTries: 0

    // Fallback if the compositor never confirms `secure`: give it a few
    // seconds in total (the surface normally maps in milliseconds), and
    // only then suspend while locked — never on the first tick.
    Timer {
        id: sleepFallback
        interval: 1500
        running: root.pendingAction === "sleep"
        repeat: true
        onTriggered: {
            if (root.pendingAction !== "sleep") return;
            if (LockState.secure) {
                root.pendingAction = "";
                root.externalSleep();
            } else if (++root.sleepFallbackTries >= 4) {
                root.pendingAction = "";
                if (LockState.locked) root.externalSleep();
            }
        }
    }
}