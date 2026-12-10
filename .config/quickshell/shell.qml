import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Services.Polkit

/*
 * Quickshell bar + session. This process is the whole session shell:
 *
 *   bar      [updates] [mpris]   [workspaces]   [quick] [tray] [matura]
 *            [weather] [bluetooth] [volume] [network] [bell] [clock]
 *   overlays launcher, power, wallpaper picker, window overview, quick
 *            settings, notifications, OSDs, polkit prompt and the PAM
 *            lockscreen.
 *
 * Every colour comes from Theme.qml (Matugen). The glass tints/alphas live in
 * Surface.qml and the module files; Hyprland's blur rules match the layer
 * namespaces declared here (see rules.lua).
 */
ShellRoot {
    id: root

    Component.onCompleted: {
        root.settings.watchFiles = true;
        WallpaperState.refresh();
        WallpaperState.restore();
    }

    NotificationServer {
        id: notifServer
        keepOnReload: true
        actionsSupported: true
        actionIconsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        inlineReplySupported: true
        onNotification: function(n) { NotifyState.push(n); }
    }

    // ── Session lock ──────────────────────────────────────────
    // Only `lock()` is exposed over IPC on purpose: unlocking must always
    // go through the PAM password prompt on the lock surface.
    WlSessionLock {
        id: sessionLock
        locked: LockState.locked
        surface: Component {
            LockScreen {}
        }

        // The compositor confirms here that a lock surface is mapped and
        // secured. PowerState holds suspend until this flips true.
        onSecureChanged: LockState.secure = sessionLock.secure
    }

    IpcHandler {
        target: "lock"
        function lock(): void { LockState.lock(); }
        function status(): bool { return LockState.locked; }
    }

    IpcHandler {
        target: "power"
        function toggle(): void { PowerState.toggle(); }
        function open(): void { PowerState.open = true; }
        function close(): void { PowerState.open = false; }
        function sleep(): void { PowerState.sleep(); }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void { WallpaperState.toggle(); }
        function apply(path: string): void { WallpaperState.apply(path); }
        function refresh(): void { WallpaperState.refresh(); }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { QuickState.toggle(); }
        function close(): void { QuickState.close(); }
    }

    IpcHandler {
        target: "prefs"
        function toggle(): void { ShellPrefs.togglePanel(); }
        function open(): void { ShellPrefs.showPanel(); }
        function close(): void { ShellPrefs.closePanel(); }
        function page(index: int): void {
            ShellPrefs.page = index;
            ShellPrefs.showPanel();
        }
        // Scriptable widget toggle, e.g. `qs ipc call prefs widget showWeather false`
        // (keys: showQuick showUpdates showMedia showTray showCountdown
        //  showWeather showBattery showDisk showBluetooth showAudio
        //  showNetwork showBell showClock).
        function widget(name: string, on: bool): void { ShellPrefs[name] = on; }
        // Reorder a widget within its bar group: `qs ipc call prefs move countdown -1`
        function move(name: string, dir: int): void { ShellPrefs.moveWidget(name, dir); }
        // Integer prefs (barSpacing, traySpacing, launcherRows):
        // `qs ipc call prefs setInt barSpacing 16`
        function setInt(name: string, value: int): void { ShellPrefs[name] = value; }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { LauncherState.toggle(); }
        function open(): void { LauncherState.show(); }
        function close(): void { LauncherState.close(); }
        // Used by scripts and for testing without synthesising key events.
        function search(text: string): void {
            LauncherState.show();
            LauncherState.setQuery(text);
        }
    }

    IpcHandler {
        target: "nightlight"
        function toggle(): void { NightLightState.toggle(); }
        function set(temperature: int): void { NightLightState.setTemperature(temperature); }
    }

    // Media transport for the XF86 keys. Routed through the same Mpris objects
    // the bar pill uses, so keys and pill never disagree about the player.
    IpcHandler {
        target: "media"
        function playpause(): void { MediaState.togglePlaying(); }
        function next(): void { MediaState.next(); }
        function previous(): void { MediaState.previous(); }
    }

    PolkitAgent {
        id: polkitAgent
    }

    // ── Bar ────────────────────────────────────────────────────
    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: barWin
                required property var modelData

                screen: modelData
                anchors {
                    top: true
                    left: true
                    right: true
                }
                margins {
                    top: 5
                    left: 8
                    right: 8
                }

                // 30px surface, 5px top margin, exclusive zone sized so the
                // gap below matches the gap above once Hyprland adds gaps_out.
                implicitHeight: 30
                color: "transparent"
                exclusionMode: ExclusionMode.Normal
                exclusiveZone: 27
                focusable: false

                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "quickshell-bar"

                // Widget components by key, instantiated by the Repeaters
                // below in ShellPrefs order (leftOrder/rightOrder), so the
                // settings panel can reorder and toggle them live. Loader
                // visibility is gated only by the show* pref (never by
                // item.visible): keepVisible:false pills would deadlock
                // behind an invisible Loader because Qt defers bindings in
                // invisible subtrees; width/height are gated instead.
                Component { id: quickComp; QuickModule {} }
                Component { id: updatesComp; UpdatesModule {} }
                Component { id: mediaComp; MprisModule {} }
                Component { id: trayComp; TrayModule {} }
                Component { id: countdownComp; CountdownModule {} }
                Component { id: weatherComp; WeatherModule {} }
                Component { id: batteryComp; BatteryModule {} }
                Component { id: diskComp; DiskModule {} }
                Component { id: bluetoothComp; BluetoothModule {} }
                Component { id: audioComp; AudioModule {} }
                Component { id: networkComp; NetworkModule {} }
                Component { id: bellComp; BellModule {} }
                Component { id: clockComp; ClockModule {} }

                readonly property var moduleComponents: ({
                    "quick": quickComp, "updates": updatesComp,
                    "media": mediaComp, "tray": trayComp,
                    "countdown": countdownComp, "weather": weatherComp,
                    "battery": batteryComp, "disk": diskComp,
                    "bluetooth": bluetoothComp, "audio": audioComp,
                    "network": networkComp, "bell": bellComp,
                    "clock": clockComp
                })

                function prefOn(key) {
                    switch (key) {
                    case "quick": return ShellPrefs.showQuick;
                    case "updates": return ShellPrefs.showUpdates;
                    case "media": return ShellPrefs.showMedia;
                    case "tray": return ShellPrefs.showTray;
                    case "countdown": return ShellPrefs.showCountdown;
                    case "weather": return ShellPrefs.showWeather;
                    case "battery": return ShellPrefs.showBattery;
                    case "disk": return ShellPrefs.showDisk;
                    case "bluetooth": return ShellPrefs.showBluetooth;
                    case "audio": return ShellPrefs.showAudio;
                    case "network": return ShellPrefs.showNetwork;
                    case "bell": return ShellPrefs.showBell;
                    case "clock": return ShellPrefs.showClock;
                    default: return true;
                    }
                }

                Row {
                    id: leftGroup
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 8
                    spacing: ShellPrefs.barSpacing

                    Repeater {
                        model: ShellPrefs.leftOrder
                        delegate: Item {
                            required property string modelData

                            implicitWidth: (visible && slotLoader.item && slotLoader.item.visible) ? slotLoader.item.implicitWidth : 0
                            implicitHeight: (visible && slotLoader.item && slotLoader.item.visible) ? slotLoader.item.implicitHeight : 0
                            visible: barWin.prefOn(modelData)

                            Loader {
                                id: slotLoader
                                anchors.fill: parent
                                sourceComponent: barWin.moduleComponents[modelData]
                            }
                        }
                    }
                }

                Row {
                    id: centerGroup
                    anchors.centerIn: parent
                    spacing: ShellPrefs.barSpacing

                    Workspaces {}
                }

                Row {
                    id: rightGroup
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.rightMargin: 8
                    spacing: ShellPrefs.barSpacing

                    Repeater {
                        model: ShellPrefs.rightOrder
                        delegate: Item {
                            required property string modelData

                            // Distinct id from the left group's slotLoader:
                            // qmllint rejects duplicate ids in one file, and
                            // keeping them apart avoids any scope confusion.
                            implicitWidth: (visible && slotLoaderR.item && slotLoaderR.item.visible) ? slotLoaderR.item.implicitWidth : 0
                            implicitHeight: (visible && slotLoaderR.item && slotLoaderR.item.visible) ? slotLoaderR.item.implicitHeight : 0
                            visible: barWin.prefOn(modelData)

                            Loader {
                                id: slotLoaderR
                                anchors.fill: parent
                                sourceComponent: barWin.moduleComponents[modelData]
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Overlays ───────────────────────────────────────────────
    Variants {
        model: Quickshell.screens
        delegate: Component {
            PolkitDialog {
                modelData: modelData
                agent: polkitAgent
            }
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            WallpaperLayer { modelData: modelData }
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            WallpaperPicker { modelData: modelData }
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            Launcher { modelData: modelData }
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            PrefsPanel { modelData: modelData }
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            Wlogout { modelData: modelData }
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            QuickPanel { modelData: modelData }
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            DimLayer { modelData: modelData }
        }
    }

    // ── Notification toasts ────────────────────────────────────
    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                required property var modelData

                screen: modelData
                anchors {
                    top: true
                    right: true
                }
                margins {
                    top: 42
                    right: 8
                }
                implicitWidth: 370
                implicitHeight: toastList.implicitHeight
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                focusable: false
                visible: NotifyState.toasts.length > 0

                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "quickshell-notify"

                Column {
                    id: toastList
                    anchors.right: parent.right
                    width: 370
                    spacing: 8
                    opacity: NotifyState.toasts.length > 0 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Repeater {
                        model: NotifyState.toasts
                        delegate: Toast {
                            // Repeater only injects modelData into the delegate's
                            // context when it is declared required this way.
                            required property var modelData
                            item: modelData
                        }
                    }
                }
            }
        }
    }

    // ── OSD stack (volume / media / caps lock / layout) ────────
    Variants {
        model: Quickshell.screens
        delegate: Component {
            OsdWindow { modelData: modelData }
        }
    }
}
