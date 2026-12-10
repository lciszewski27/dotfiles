import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import "Ui.js" as Ui

/*
 * QuickPanel.qml
 *
 * The quick-settings surface: a glass card centred under the bar, opened from
 * the toolbar pill or `qs ipc call settings toggle`.
 *
 * It is a panel, not a popover, because it holds several groups:
 *
 *   top     tiles: Wi-Fi, Bluetooth, Do-not-disturb, Night light,
 *                  Light/dark, Power profile
 *   middle  the audio device picker + volume, and the now-playing card
 *   footer  the session row (lock / wallpaper / suspend)
 *
 * Every toggle reads its live value straight from the owning singleton and
 * writes through the service API; the panel keeps no state of its own, so it
 * cannot drift from the bar or from an external tool (nmcli, bluetoothctl).
 *
 * One instance per screen; all share QuickState.open.
 */
PanelWindow {
    id: win

    required property var modelData

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    // Start below the bar strip (bar is at y=5..35) so the card never covers
    // the modules it was opened from.
    margins.top: 38
    // Follow the card height: a fixed height clipped the footer whenever the
    // content grew (taller tiles, expanded audio list, now-playing card).
    // Unconditional: collapsing to 1px on close clipped the 170ms fade-out
    // (visible is gated by anim, so height can stay full while closing).
    implicitHeight: card.implicitHeight + 6
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: win.open
    visible: win.anim > 0.01

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-quick"

    property bool open: QuickState.open

    // Greeting/date must come from a clock with notifies: `new Date()` in a
    // binding has no dependencies and froze at instance creation (these
    // per-screen instances live for the whole session).
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    property real anim: 0
    Behavior on anim { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
    onOpenChanged: win.anim = win.open ? 1 : 0

    // A click anywhere outside the card closes the panel; the full-width
    // surface makes "outside" cover the rest of the screen, not just the card.
    MouseArea {
        anchors.fill: parent
        enabled: win.open
        onClicked: QuickState.close()
    }

    Surface {
        id: card
        width: 420
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 0
        radius: 20
        implicitHeight: body.implicitHeight + 28
        clip: true
        raised: true
        tintOpacity: 0.92
        opacity: win.anim
        scale: 0.97 + win.anim * 0.03
        transformOrigin: Item.Top

        // Stop clicks inside the card from reaching the close-outside area.
        MouseArea { anchors.fill: parent }

        Column {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // ── Header ─────────────────────────────────────────
            Row {
                width: parent.width
                spacing: 10

                Column {
                    width: parent.width - 34
                    spacing: 1

                    Text {
                        width: parent.width
                        text: {
                            var h = clock.date.getHours();
                            var who = Quickshell.env("USER") || "you";
                            var greet = h < 5 ? "Good night" : h < 12 ? "Good morning"
                                : h < 18 ? "Good afternoon" : "Good evening";
                            return greet + ", " + who;
                        }
                        color: Theme.glassText
                        font.family: Theme.fontUi
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: Qt.formatDateTime(clock.date, Theme.longDate)
                        color: Theme.glassTextDim
                        font.family: Theme.fontUi
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    width: 26
                    height: 26
                    radius: 8
                    color: closeArea.containsMouse ? Theme.glassRaised : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: Theme.glassTextDim
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: QuickState.close()
                    }
                }
            }

            // ── Tiles ───────────────────────────────────────────
            Grid {
                width: parent.width
                columns: 2
                spacing: 8

                QTile {
                    width: (parent.width - 8) / 2
                    glyph: Networking.wifiEnabled ? Ui.wifiIcon(netWifiStrength) : "󰤭"
                    title: "Wi-Fi"
                    detail: Networking.wifiEnabled ? netName() : "Off"
                    checked: Networking.wifiEnabled
                    interactive: !netChanging
                    onClicked: {
                        // netChanging was declared but never set, so rapid
                        // double-clicks re-issued the async toggle. Disable
                        // the tile briefly while NM applies the change.
                        win.netChanging = true;
                        netChangeTimer.restart();
                        Networking.wifiEnabled = !Networking.wifiEnabled;
                    }
                }

                QTile {
                    width: (parent.width - 8) / 2
                    glyph: btAdapter && btAdapter.enabled ? "󰂯" : "󰂲"
                    title: "Bluetooth"
                    detail: btAdapter && btAdapter.enabled
                        ? (btConnected() > 0 ? btConnected() + " connected" : "On")
                        : "Off"
                    checked: btAdapter ? btAdapter.enabled : false
                    interactive: !!btAdapter
                    onClicked: if (btAdapter) btAdapter.enabled = !btAdapter.enabled
                }

                QTile {
                    width: (parent.width - 8) / 2
                    glyph: NotifyState.dnd ? "󰪑" : "󰂚"
                    title: "Do not disturb"
                    detail: NotifyState.dnd ? "Notifications held" : "Notifications on"
                    checked: NotifyState.dnd
                    onClicked: NotifyState.dnd = !NotifyState.dnd
                }

                QTile {
                    width: (parent.width - 8) / 2
                    glyph: "󰔎"
                    title: "Night light"
                    detail: NightLightState.available
                        ? (NightLightState.enabled
                            ? Math.round(NightLightState.temperature) + "K" : "Off")
                        : "hyprsunset missing"
                    checked: NightLightState.enabled
                    interactive: NightLightState.available
                    onClicked: NightLightState.toggle()
                }

                QTile {
                    width: (parent.width - 8) / 2
                    glyph: NightLightState.darkMode ? "󰖔" : "󰖙"
                    title: "Appearance"
                    detail: NightLightState.darkMode ? "Dark" : "Light"
                    checked: NightLightState.darkMode
                    interactive: !NightLightState.schemeChanging
                    onClicked: NightLightState.toggleScheme()
                }

                QTile {
                    width: (parent.width - 8) / 2
                    glyph: powerGlyph()
                    title: "Power mode"
                    detail: PowerProfile.toString(PowerProfiles.profile)
                    checked: PowerProfiles.profile === PowerProfile.Performance
                    interactive: PowerProfiles.hasPerformanceProfile
                    onClicked: cycleProfile()
                }
            }

            // ── Night light temperature ─────────────────────────
            Row {
                width: parent.width
                spacing: 8
                visible: NightLightState.enabled && NightLightState.available

                Text {
                    width: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰔎"
                    color: Theme.glassTextDim
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    horizontalAlignment: Text.AlignHCenter
                }

                Controls.Slider {
                    id: tempSlider
                    // icon 18 + spacing 8 + spacing 8 + value label 42
                    width: parent.width - 76
                    from: 2000
                    to: 6500
                    stepSize: 100
                    // Warmer is lower: invert so dragging right warms the screen.
                    value: Math.round(NightLightState.temperature)
                    onMoved: NightLightState.setTemperature(value)

                    background: Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Theme.glassBorder
                        Rectangle {
                            width: parent.width * tempSlider.visualPosition
                            height: parent.height
                            radius: 2
                            color: Theme.accent
                        }
                    }
                    handle: Rectangle {
                        x: tempSlider.visualPosition * (tempSlider.width - width)
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10
                        height: 10
                        radius: 5
                        color: Theme.accent
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 42
                    text: Math.round(tempSlider.value) + "K"
                    color: Theme.glassTextDim
                    font.family: Theme.fontUi
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    maximumLineCount: 1
                    elide: Text.ElideRight
                }
            }

            // ── Audio ───────────────────────────────────────────
            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.glassBorder.r, Theme.glassBorder.g, Theme.glassBorder.b, 0.5)
            }

            Row {
                width: parent.width
                spacing: 10

                Column {
                    // Two 34px buttons + two 10px row spacings.
                    width: parent.width - 88
                    spacing: 4

                    Row {
                        width: parent.width
                        spacing: 8

                        Text {
                            width: 20
                            anchors.verticalCenter: parent.verticalCenter
                            text: Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio.muted
                                ? "󰝟" : "󰕾"
                            color: Theme.glassTextDim
                            font.family: Theme.fontMono
                            font.pixelSize: 15
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Text {
                            // icon 20 + spacing 8 + spacing 8 + chevron 24
                            width: parent.width - 60
                            anchors.verticalCenter: parent.verticalCenter
                            text: audioSinkName()
                            color: Theme.glassText
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            width: 24
                            height: 20
                            anchors.verticalCenter: parent.verticalCenter
                            cursorShape: Qt.PointingHandCursor
                            Text {
                                anchors.centerIn: parent
                                text: audioMenu.expanded ? "󰅃" : "󰅀"
                                color: Theme.glassTextDim
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                            }
                            onClicked: audioMenu.expanded = !audioMenu.expanded
                        }
                    }

                    Controls.Slider {
                        id: volSlider
                        width: parent.width
                        from: 0
                        to: 1
                        stepSize: 0.02
                        value: Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio
                            ? Pipewire.defaultAudioSink.audio.volume : 0
                        onMoved: {
                            var sink = Pipewire.defaultAudioSink;
                            if (sink && sink.audio) sink.audio.volume = value;
                        }

                        background: Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 5
                            radius: 2.5
                            color: Theme.glassBorder
                            Rectangle {
                                width: parent.width * volSlider.visualPosition
                                height: parent.height
                                radius: 2.5
                                color: Theme.accent
                            }
                        }
                        handle: Rectangle {
                            x: volSlider.visualPosition * (volSlider.width - width)
                            anchors.verticalCenter: parent.verticalCenter
                            width: 10
                            height: 10
                            radius: 5
                            color: Theme.accent
                        }
                    }
                }

                // Mute button
                Surface {
                    width: 34
                    height: 34
                    radius: 10
                    hovered: muteArea.containsMouse
                    tint: Theme.glass

                    Text {
                        anchors.centerIn: parent
                        text: sinkMuted ? "󰝟" : "󰕾"
                        color: sinkMuted ? Theme.m3Error : Theme.glassText
                        font.family: Theme.fontMono
                        font.pixelSize: 15
                    }

                    MouseArea {
                        id: muteArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var sink = Pipewire.defaultAudioSink;
                            if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
                        }
                    }
                }

                // Open mixer
                Surface {
                    width: 34
                    height: 34
                    radius: 10
                    hovered: mixArea.containsMouse

                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        color: Theme.glassTextDim
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: mixArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["pavucontrol"])
                    }
                }
            }

            // Audio device list, collapsed by default.
            Column {
                id: audioMenu
                width: parent.width
                spacing: 4
                // Expanded state, owned here and flipped by the chevron.
                property bool expanded: false
                visible: audioMenu.expanded

                Repeater {
                    model: audioSinks
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width
                        height: 30
                        radius: 8
                        color: sinkRow.containsMouse ? Theme.glassRaised : "transparent"

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 16
                            text: (Pipewire.defaultAudioSink === modelData ? "✓  " : "    ")
                                + (modelData.description || modelData.name || "output")
                            color: modelData === Pipewire.defaultAudioSink
                                ? Theme.accent : Theme.glassTextDim
                            font.family: Theme.fontUi
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: sinkRow
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Pipewire.preferredDefaultAudioSink = modelData;
                                audioMenu.expanded = false;
                            }
                        }
                    }
                }
            }

            // ── Now playing ─────────────────────────────────────
            Surface {
                width: parent.width
                height: 62
                radius: 14
                clip: true
                visible: nowPlayer !== null

                Row {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    Rectangle {
                        width: 42
                        height: 42
                        radius: 8
                        color: Theme.glassRaised
                        clip: true

                        property bool hasArt: false

                        Image {
                            anchors.fill: parent
                            source: {
                                if (!nowPlayer) return "";
                                var u = nowPlayer.trackArtUrl || "";
                                if (u.indexOf("image://") === 0 || u.indexOf("file://") === 0 ||
                                    u.charAt(0) === "/") return u;
                                return u !== "" ? Quickshell.iconPath(u, "") : "";
                            }
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            onStatusChanged: parent.hasArt = (status === Image.Ready)
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !parent.hasArt
                            text: "󰎆"
                            color: Theme.glassTextDim
                            font.family: Theme.fontMono
                            font.pixelSize: 18
                        }
                    }

                    Column {
                        // artwork 42 + spacing 10 + transport row 102
                        // (3 x 30px buttons + 2 x 6px spacing) + spacing 10.
                        // The old -96 left the row 26px too wide, pushing the
                        // next-track button outside the card.
                        width: parent.width - 42 - 102 - 20
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: nowPlayer ? (nowPlayer.trackTitle || "Unknown title") : ""
                            color: Theme.glassText
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: nowPlayer ? (nowPlayer.trackArtist || "") : ""
                            color: Theme.glassTextDim
                            font.family: Theme.fontUi
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: nowPlayer && nowPlayer.length > 0
                                ? Ui.clockDuration(nowPlayer.position) + " / "
                                    + Ui.clockDuration(nowPlayer.length)
                                : ""
                            visible: text !== ""
                            color: Theme.glassTextDim
                            font.family: Theme.fontUi
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        TransportButton {
                            glyph: "󰒮"
                            onClicked: if (nowPlayer) nowPlayer.previous()
                        }

                        TransportButton {
                            glyph: nowPlayer && nowPlayer.isPlaying ? "󰏤" : "󰐊"
                            accent: true
                            onClicked: if (nowPlayer) nowPlayer.togglePlaying()
                        }

                        TransportButton {
                            glyph: "󰒭"
                            onClicked: if (nowPlayer) nowPlayer.next()
                        }
                    }
                }
            }

            // ── Session footer ──────────────────────────────────
            Row {
                width: parent.width
                spacing: 8

                SessionButton {
                    width: (parent.width - 16) / 3
                    glyph: "󰌾"
                    label: "Lock"
                    onClicked: { QuickState.close(); LockState.lock(); }
                }

                SessionButton {
                    width: (parent.width - 16) / 3
                    glyph: "󰖔"
                    label: "Wallpaper"
                    onClicked: { QuickState.close(); WallpaperState.toggle(); }
                }

                SessionButton {
                    width: (parent.width - 16) / 3
                    glyph: "󰒲"
                    label: "Suspend"
                    onClicked: { QuickState.close(); PowerState.sleep(); }
                }
            }
        }
    }

    // ── Helper components ─────────────────────────────────────
    component TransportButton: Surface {
        property string glyph: ""
        property bool accent: false
        signal clicked()
        width: 30
        height: 30
        radius: 9
        hovered: tbArea.containsMouse
        tint: Theme.glass

        Text {
            anchors.centerIn: parent
            text: parent.glyph
            color: parent.accent ? Theme.glassText : Theme.glassTextDim
            font.family: Theme.fontMono
            font.pixelSize: 13
        }

        MouseArea {
            id: tbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    component SessionButton: Surface {
        property string glyph: ""
        property string label: ""
        signal clicked()
        height: 38
        radius: 12
        hovered: sbArea.containsMouse

        Row {
            anchors.centerIn: parent
            spacing: 6

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.parent.glyph
                color: Theme.glassTextDim
                font.family: Theme.fontMono
                font.pixelSize: 13
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.parent.label
                color: Theme.glassText
                font.family: Theme.fontUi
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }

        MouseArea {
            id: sbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    // ── Read-only helpers (bindings) ──────────────────────────
    property var btAdapter: Bluetooth.defaultAdapter
    property var nowPlayer: MediaState.activePlayer()
    property var audioSinks: {
        var all = Pipewire.nodes.values;
        var out = [];
        for (var i = 0; i < all.length; i++) {
            if (all[i].isSink && all[i].audio) out.push(all[i]);
        }
        return out;
    }
    property bool sinkMuted: Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio
        ? Pipewire.defaultAudioSink.audio.muted : false
    property real netWifiStrength: {
        var devs = Networking.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi && devs[i].connected && devs[i].network)
                return devs[i].network.signalStrength || 0;
        }
        return 0;
    }
    property bool netChanging: false

    Timer {
        id: netChangeTimer
        interval: 1500
        onTriggered: win.netChanging = false
    }

    function netName() {
        var devs = Networking.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].connected && devs[i].network) return devs[i].network.name || devs[i].name;
        }
        return Networking.connectivity === NetworkConnectivity.Full ? "Connected" : "Disconnected";
    }

    function btConnected() {
        if (!btAdapter) return 0;
        var devs = btAdapter.devices.values;
        var n = 0;
        for (var i = 0; i < devs.length; i++) if (devs[i].connected) n++;
        return n;
    }

    function audioSinkName() {
        var sink = Pipewire.defaultAudioSink;
        if (!sink) return "No output";
        return sink.description || sink.name || "Output";
    }

    function powerGlyph() {
        if (PowerProfiles.profile === PowerProfile.PowerSaver) return "󰌪";
        if (PowerProfiles.profile === PowerProfile.Performance) return "󰓅";
        return "󰗤";
    }

    function cycleProfile() {
        if (PowerProfiles.profile === PowerProfile.Balanced) {
            PowerProfiles.profile = PowerProfile.Performance;
        } else if (PowerProfiles.profile === PowerProfile.Performance) {
            PowerProfiles.profile = PowerProfile.PowerSaver;
        } else {
            PowerProfiles.profile = PowerProfile.Balanced;
        }
    }
}