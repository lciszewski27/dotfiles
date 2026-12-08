pragma Singleton

import QtQuick
import Quickshell

/*
 * OverviewState.qml
 *
 * Open flag for the window overview (expoé). A singleton for the same reason as
 * QuickState: the bar hint, the keyboard shortcut and the overlay all need the
 * same boolean.
 */
Singleton {
    id: root

    property bool open: false
    // Index of the highlighted window while the overview is open.
    property int selected: 0

    function toggle() {
        root.open = !root.open;
        if (root.open) root.selected = 0;
    }

    function close() { root.open = false; }
}