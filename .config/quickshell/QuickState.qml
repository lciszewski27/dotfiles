pragma Singleton

import QtQuick
import Quickshell

/*
 * QuickState.qml
 *
 * Shared open/close flag for the Quick Settings panel. Kept as a singleton (like
 * PowerState / WallpaperState) so any IPC caller, the bar pill and the panel
 * itself agree on one boolean instead of three copies drifting apart.
 *
 * The toggles themselves read their live state straight from the service
 * singletons (Networking, Bluetooth, NotifyState, NightLightState, …), so this
 * file deliberately holds no duplicated state.
 */
Singleton {
    id: root

    property bool open: false
    // Which tab the panel last showed; survives closing and reopening.
    property int tab: 0

    function toggle() { root.open = !root.open; }
    function show() { root.open = true; }
    function close() { root.open = false; }
}