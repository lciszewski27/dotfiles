import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower

/*
 * PrefsPanel.qml
 *
 * Shell settings, modelled on a desktop-environment preference window:
 * category sidebar on the left, one page per category on the right.
 *
 *   Appearance  dark/light scheme, night light, wallpaper actions
 *   Bar widgets toggle the bar modules (persisted by ShellPrefs)
 *   System      Wi-Fi, Bluetooth, do-not-disturb, power profile, media
 *   Session     lock/suspend/restart/shutdown/logout + shell info
 *
 * Every control reads and writes the owning singleton (Networking,
 * Bluetooth, NightLightState, NotifyState, PowerState, ShellPrefs…), so the
 * panel cannot drift from the bar, the quick panel or external tools.
 *
 * Opened with `qs ipc call prefs toggle` (SUPER+comma) or from the launcher
 * ("Settings"). One instance per screen, all bound to ShellPrefs.open.
 */
PanelWindow {
    id: win

    required property var modelData

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: true
    visible: win.anim > 0.01

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-prefs"

    property bool opened: ShellPrefs.open
    property real anim: 0
    Behavior on anim { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
    onOpenedChanged: {
        win.anim = win.opened ? 1 : 0;
        if (win.opened) {
            pageFlick.contentY = 0;
            win.refreshGSettings();
        }
    }

    readonly property var categories: [
        { "label": "Appearance" },
        { "label": "Desktop" },
        { "label": "Bar widgets" },
        { "label": "System" },
        { "label": "Session" }
    ]
    readonly property var btAdapter: Bluetooth.defaultAdapter

    // ── GNOME interface settings (gsettings), loaded on open ──
    property string gUiFont: ""
    property string gMonoFont: ""
    property string gDocFont: ""
    property string gIconTheme: ""
    property string gGtkTheme: ""
    property string gCursorTheme: ""
    property string gAccent: "purple"
    property int gCursorSize: 24
    property real gTextScaling: 1.0
    property bool gAnimations: true
    property bool gBatteryPct: false
    property bool gClock24: true
    property bool gClockWeekday: false
    property bool gClockDate: true

    // Option lists for the Desktop pickers, filled asynchronously.
    property var fontFamilies: []
    property var iconThemes: []
    property var gtkThemes: []
    property var cursorThemes: []

    Component.onCompleted: win.refreshGSettings()

    Item {
        anchors.fill: parent
        focus: ShellPrefs.open
        Keys.onEscapePressed: function(event) {
            ShellPrefs.closePanel();
            event.accepted = true;
        }
    }

    // No fullscreen dim, like the launcher: the card is a frosted-glass
    // body (the quickshell-prefs blur rule in rules.lua) floating over the
    // sharp session behind it; only the card itself is blurred.

    MouseArea {
        anchors.fill: parent
        enabled: ShellPrefs.open
        onClicked: ShellPrefs.closePanel()
    }

    Surface {
        id: card

        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 880)
        height: Math.min(parent.height - 80, 580)
        radius: 22
        raised: true
        tintOpacity: 0.62
        clip: true
        opacity: win.anim
        scale: 0.97 + win.anim * 0.03
        transformOrigin: Item.Center

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Column {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // ── Header ─────────────────────────────────────────
            Item {
                width: parent.width
                height: 34

                Text {
                    id: settingsTitle
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Settings"
                    color: Theme.glassText
                    font.family: Theme.fontUi
                    font.pixelSize: 20
                    font.weight: Font.Bold
                }

                Text {
                    anchors.left: settingsTitle.right
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Quickshell"
                    color: Theme.glassTextDim
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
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
                        onClicked: ShellPrefs.closePanel()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.glassBorder.r, Theme.glassBorder.g,
                               Theme.glassBorder.b, 0.5)
            }

            // ── Sidebar + page ─────────────────────────────────
            Row {
                width: parent.width
                height: parent.height - 34 - 1 - 28
                spacing: 12

                Column {
                    width: 180
                    height: parent.height
                    spacing: 6

                    Repeater {
                        model: win.categories
                        delegate: Rectangle {
                            required property var modelData
                            required property int index

                            width: parent.width
                            height: 38
                            radius: 11
                            color: index === ShellPrefs.page
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g,
                                          Theme.accent.b, 0.20)
                                : (sideMouse.containsMouse
                                    ? Qt.rgba(1, 1, 1, 0.05) : "transparent")

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                color: index === ShellPrefs.page ? Theme.glassText : Theme.glassTextDim
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                id: sideMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ShellPrefs.page = index;
                                    pageFlick.contentY = 0;
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: 1
                    height: parent.height
                    color: Qt.rgba(Theme.glassBorder.r, Theme.glassBorder.g,
                                   Theme.glassBorder.b, 0.5)
                }

                Flickable {
                    id: pageFlick
                    width: parent.parent.width - 205
                    height: parent.height
                    contentWidth: width
                    contentHeight: pages.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: pages
                        width: parent.width
                        spacing: 12

                        // ── Appearance ─────────────────────────
                        Column {
                            width: parent.width
                            spacing: 2
                            visible: ShellPrefs.page === 0

                            Text {
                                text: "Appearance"
                                color: Theme.glassText
                                font.family: Theme.fontUi
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }

                            SettingRow {
                                width: parent.width
                                title: "Dark mode"
                                subtitle: NightLightState.darkMode ? "Dark theme" : "Light theme"
                                checked: NightLightState.darkMode
                                onToggled: function(on) {
                                    if (on !== NightLightState.darkMode)
                                        NightLightState.toggleScheme();
                                }
                            }

                            SettingRow {
                                width: parent.width
                                title: "Night light"
                                subtitle: NightLightState.available
                                    ? (NightLightState.enabled ? "On · filters blue light" : "Off")
                                    : "hyprsunset is not installed"
                                checked: NightLightState.enabled
                                disabled: !NightLightState.available
                                onToggled: function(on) {
                                    if (on !== NightLightState.enabled)
                                        NightLightState.toggle();
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 10
                                visible: NightLightState.enabled && NightLightState.available

                                Text {
                                    width: 96
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Temperature"
                                    color: Theme.glassTextDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }

                                Controls.Slider {
                                    id: tempSlider
                                    width: parent.width - 192
                                    anchors.verticalCenter: parent.verticalCenter
                                    from: 2000
                                    to: 6500
                                    stepSize: 100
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
                                    width: 56
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Math.round(tempSlider.value) + "K"
                                    color: Theme.glassTextDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            Item {
                                width: parent.width
                                height: 52

                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 190
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: "Wallpaper"
                                        color: Theme.glassText
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: "Accent colours follow the Matugen theme"
                                        color: Theme.glassTextDim
                                        font.family: Theme.fontUi
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }

                                ActionButton {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 150
                                    label: "Open picker"
                                    onClicked: {
                                        ShellPrefs.closePanel();
                                        WallpaperState.toggle();
                                    }
                                }
                            }

                            Item {
                                width: parent.width
                                height: 52

                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 190
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: "Shuffle wallpaper"
                                        color: Theme.glassText
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: "Apply a random image and regenerate the theme"
                                        color: Theme.glassTextDim
                                        font.family: Theme.fontUi
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }

                                ActionButton {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 150
                                    label: "Shuffle"
                                    onClicked: win.shuffleWallpaper()
                                }
                            }
                        }

                        // ── Desktop (GNOME/gsettings) ──────────
                        Column {
                            width: parent.width
                            spacing: 2
                            visible: ShellPrefs.page === 1

                            Text {
                                text: "Desktop"
                                color: Theme.glassText
                                font.family: Theme.fontUi
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }

                            Text {
                                text: "GNOME interface settings via gsettings. The interface font also restyles this shell."
                                color: Theme.glassTextDim
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            Text {
                                text: "Fonts"
                                color: Theme.accent
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }

                            PickerField {
                                width: parent.width
                                title: "Interface font"
                                subtitle: "GTK apps and the shell UI"
                                value: win.gUiFont
                                options: win.fontFamilies
                                previewFont: true
                                onPicked: function(family) {
                                    win.applyInterfaceFont(family + win.fontSuffix(win.gUiFont));
                                }
                            }

                            PickerField {
                                width: parent.width
                                title: "Monospace font"
                                subtitle: "Shell bar icons need a Nerd Font for glyphs"
                                value: win.gMonoFont
                                options: win.fontFamilies
                                previewFont: true
                                onPicked: function(family) {
                                    win.applyMonoFont(family + win.fontSuffix(win.gMonoFont));
                                }
                            }

                            PickerField {
                                width: parent.width
                                title: "Document font"
                                subtitle: "Documents and e-book readers"
                                value: win.gDocFont
                                options: win.fontFamilies
                                previewFont: true
                                onPicked: function(family) {
                                    var v = family + win.fontSuffix(win.gDocFont);
                                    win.gDocFont = v;
                                    win.gsetString("document-font-name", v);
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 10
                                height: 36

                                Text {
                                    width: 200
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Text scaling"
                                    color: Theme.glassText
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Controls.Slider {
                                    id: textScaleSlider
                                    width: parent.width - 320
                                    anchors.verticalCenter: parent.verticalCenter
                                    from: 0.75
                                    to: 1.5
                                    stepSize: 0.05
                                    value: win.gTextScaling
                                    onPressedChanged: {
                                        if (!pressed) {
                                            win.gTextScaling = value;
                                            win.gsetDouble("text-scaling-factor", value);
                                        }
                                    }

                                    background: Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 4
                                        radius: 2
                                        color: Theme.glassBorder
                                        Rectangle {
                                            width: parent.width * textScaleSlider.visualPosition
                                            height: parent.height
                                            radius: 2
                                            color: Theme.accent
                                        }
                                    }
                                    handle: Rectangle {
                                        x: textScaleSlider.visualPosition * (textScaleSlider.width - width)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 10
                                        height: 10
                                        radius: 5
                                        color: Theme.accent
                                    }
                                }

                                Text {
                                    width: 100
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Math.round(textScaleSlider.value * 100) / 100 + "×"
                                    color: Theme.glassTextDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            Text {
                                text: "Theme"
                                color: Theme.accent
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }

                            PickerField {
                                width: parent.width
                                title: "Icon theme"
                                subtitle: "GTK applications"
                                value: win.gIconTheme
                                options: win.iconThemes
                                onPicked: function(v) {
                                    win.gIconTheme = v;
                                    win.gsetString("icon-theme", v);
                                }
                            }

                            PickerField {
                                width: parent.width
                                title: "GTK theme"
                                subtitle: "GTK applications"
                                value: win.gGtkTheme
                                options: win.gtkThemes
                                onPicked: function(v) {
                                    win.gGtkTheme = v;
                                    win.gsetString("gtk-theme", v);
                                }
                            }

                            PickerField {
                                width: parent.width
                                title: "Cursor theme"
                                subtitle: "Pointer theme for GTK/XWayland"
                                value: win.gCursorTheme
                                options: win.cursorThemes
                                onPicked: function(v) {
                                    win.gCursorTheme = v;
                                    win.gsetString("cursor-theme", v);
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 10
                                height: 36

                                Text {
                                    width: 200
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Cursor size"
                                    color: Theme.glassText
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Controls.Slider {
                                    id: cursorSizeSlider
                                    width: parent.width - 320
                                    anchors.verticalCenter: parent.verticalCenter
                                    from: 16
                                    to: 64
                                    stepSize: 4
                                    value: win.gCursorSize
                                    onPressedChanged: {
                                        if (!pressed) {
                                            win.gCursorSize = Math.round(value);
                                            win.gsetInt("cursor-size", Math.round(value));
                                        }
                                    }

                                    background: Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 4
                                        radius: 2
                                        color: Theme.glassBorder
                                        Rectangle {
                                            width: parent.width * cursorSizeSlider.visualPosition
                                            height: parent.height
                                            radius: 2
                                            color: Theme.accent
                                        }
                                    }
                                    handle: Rectangle {
                                        x: cursorSizeSlider.visualPosition * (cursorSizeSlider.width - width)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 10
                                        height: 10
                                        radius: 5
                                        color: Theme.accent
                                    }
                                }

                                Text {
                                    width: 100
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Math.round(cursorSizeSlider.value) + " px"
                                    color: Theme.glassTextDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            Item {
                                width: parent.width
                                height: 64

                                Column {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    spacing: 4

                                    Text {
                                        text: "Accent colour"
                                        color: Theme.glassText
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }

                                    Row {
                                        spacing: 6

                                        Repeater {
                                            model: [
                                                { "name": "blue", "color": "#3584e4" },
                                                { "name": "teal", "color": "#2190a4" },
                                                { "name": "green", "color": "#3a9e4f" },
                                                { "name": "yellow", "color": "#d9a521" },
                                                { "name": "orange", "color": "#e66100" },
                                                { "name": "pink", "color": "#e11585" },
                                                { "name": "purple", "color": "#9141ac" },
                                                { "name": "red", "color": "#c01c28" },
                                                { "name": "slate", "color": "#5c616c" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData

                                                width: 58
                                                height: 28
                                                radius: 8
                                                color: modelData.color
                                                border.width: win.gAccent === modelData.name ? 2 : 0
                                                border.color: Theme.glassText

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.name
                                                    color: modelData.name === "yellow" ? "#1a1a1a" : "white"
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: 10
                                                    font.weight: Font.Bold
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        win.gAccent = modelData.name;
                                                        win.gsetString("accent-color", modelData.name);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "Interface"
                                color: Theme.accent
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }

                            SettingRow {
                                width: parent.width
                                title: "Animations"
                                subtitle: "System-wide interface animations"
                                checked: win.gAnimations
                                onToggled: function(on) {
                                    win.gAnimations = on;
                                    win.gsetBool("enable-animations", on);
                                }
                            }

                            SettingRow {
                                width: parent.width
                                title: "Battery percentage"
                                subtitle: "Show charge level next to the battery"
                                checked: win.gBatteryPct
                                onToggled: function(on) {
                                    win.gBatteryPct = on;
                                    win.gsetBool("show-battery-percentage", on);
                                }
                            }

                            SettingRow {
                                width: parent.width
                                title: "24-hour clock"
                                subtitle: "Clock format for GTK applications"
                                checked: win.gClock24
                                onToggled: function(on) {
                                    win.gClock24 = on;
                                    win.gsetString("clock-format", on ? "24h" : "12h");
                                }
                            }

                            SettingRow {
                                width: parent.width
                                title: "Show weekday in clock"
                                subtitle: "Weekday next to the time"
                                checked: win.gClockWeekday
                                onToggled: function(on) {
                                    win.gClockWeekday = on;
                                    win.gsetBool("clock-show-weekday", on);
                                }
                            }

                            SettingRow {
                                width: parent.width
                                title: "Show date in clock"
                                subtitle: "Date next to the time"
                                checked: win.gClockDate
                                onToggled: function(on) {
                                    win.gClockDate = on;
                                    win.gsetBool("clock-show-date", on);
                                }
                            }
                        }

                        // ── Bar widgets ────────────────────────
                        Column {
                            width: parent.width
                            spacing: 2
                            visible: ShellPrefs.page === 2

                            Text {
                                text: "Bar widgets"
                                color: Theme.glassText
                                font.family: Theme.fontUi
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }

                            Text {
                                text: "Shown on the top bar. Changes apply immediately and are remembered."
                                color: Theme.glassTextDim
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            SettingRow {
                                width: parent.width
                                title: "Control centre button"
                                subtitle: "Opens Quick Settings"
                                checked: ShellPrefs.showQuick
                                onToggled: function(on) { ShellPrefs.showQuick = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Updates"
                                subtitle: "Pending package updates"
                                checked: ShellPrefs.showUpdates
                                onToggled: function(on) { ShellPrefs.showUpdates = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Now playing"
                                subtitle: "Media player pill"
                                checked: ShellPrefs.showMedia
                                onToggled: function(on) { ShellPrefs.showMedia = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "System tray"
                                subtitle: "Status notifier icons"
                                checked: ShellPrefs.showTray
                                onToggled: function(on) { ShellPrefs.showTray = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Countdown"
                                subtitle: "Countdown timer pill"
                                checked: ShellPrefs.showCountdown
                                onToggled: function(on) { ShellPrefs.showCountdown = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Weather"
                                subtitle: "Current weather pill"
                                checked: ShellPrefs.showWeather
                                onToggled: function(on) { ShellPrefs.showWeather = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Battery"
                                subtitle: "Charge level (laptops, via UPower)"
                                checked: ShellPrefs.showBattery
                                onToggled: function(on) { ShellPrefs.showBattery = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Disk"
                                subtitle: "Root filesystem usage"
                                checked: ShellPrefs.showDisk
                                onToggled: function(on) { ShellPrefs.showDisk = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Bluetooth"
                                subtitle: "Bluetooth status and devices"
                                checked: ShellPrefs.showBluetooth
                                onToggled: function(on) { ShellPrefs.showBluetooth = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Audio"
                                subtitle: "Volume slider pill"
                                checked: ShellPrefs.showAudio
                                onToggled: function(on) { ShellPrefs.showAudio = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Network"
                                subtitle: "Connection and speed pill"
                                checked: ShellPrefs.showNetwork
                                onToggled: function(on) { ShellPrefs.showNetwork = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Notifications"
                                subtitle: "Bell, unread count and do-not-disturb"
                                checked: ShellPrefs.showBell
                                onToggled: function(on) { ShellPrefs.showBell = on; }
                            }
                            SettingRow {
                                width: parent.width
                                title: "Clock"
                                subtitle: "Time and calendar pill"
                                checked: ShellPrefs.showClock
                                onToggled: function(on) { ShellPrefs.showClock = on; }
                            }

                            Item {
                                width: parent.width
                                height: 52

                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 190
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: "Launcher rows"
                                        color: Theme.glassText
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: "Visible results in the launcher"
                                        color: Theme.glassTextDim
                                        font.family: Theme.fontUi
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }

                                Row {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8

                                    ActionButton {
                                        width: 44
                                        label: "−"
                                        onClicked: {
                                            ShellPrefs.launcherRows = Math.max(4,
                                                Math.min(12, ShellPrefs.launcherRows - 1));
                                        }
                                    }

                                    Text {
                                        width: 36
                                        anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignHCenter
                                        text: ShellPrefs.launcherRows
                                        color: Theme.glassText
                                        font.family: Theme.fontUi
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                    }

                                    ActionButton {
                                        width: 44
                                        label: "+"
                                        onClicked: {
                                            ShellPrefs.launcherRows = Math.max(4,
                                                Math.min(12, ShellPrefs.launcherRows + 1));
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "Spacing"
                                color: Theme.accent
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }

                            Row {
                                width: parent.width
                                spacing: 10
                                height: 36

                                Text {
                                    width: 200
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Bar spacing"
                                    color: Theme.glassText
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Controls.Slider {
                                    id: barSpacingSlider
                                    width: parent.width - 320
                                    anchors.verticalCenter: parent.verticalCenter
                                    from: 0
                                    to: 24
                                    stepSize: 1
                                    value: ShellPrefs.barSpacing
                                    onPressedChanged: {
                                        if (!pressed)
                                            ShellPrefs.barSpacing = Math.round(value);
                                    }

                                    background: Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 4
                                        radius: 2
                                        color: Theme.glassBorder
                                        Rectangle {
                                            width: parent.width * barSpacingSlider.visualPosition
                                            height: parent.height
                                            radius: 2
                                            color: Theme.accent
                                        }
                                    }
                                    handle: Rectangle {
                                        x: barSpacingSlider.visualPosition * (barSpacingSlider.width - width)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 10
                                        height: 10
                                        radius: 5
                                        color: Theme.accent
                                    }
                                }

                                Text {
                                    width: 100
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Math.round(barSpacingSlider.value) + " px"
                                    color: Theme.glassTextDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 10
                                height: 36

                                Text {
                                    width: 200
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Tray icon spacing"
                                    color: Theme.glassText
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Controls.Slider {
                                    id: traySpacingSlider
                                    width: parent.width - 320
                                    anchors.verticalCenter: parent.verticalCenter
                                    from: 0
                                    to: 24
                                    stepSize: 1
                                    value: ShellPrefs.traySpacing
                                    onPressedChanged: {
                                        if (!pressed)
                                            ShellPrefs.traySpacing = Math.round(value);
                                    }

                                    background: Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 4
                                        radius: 2
                                        color: Theme.glassBorder
                                        Rectangle {
                                            width: parent.width * traySpacingSlider.visualPosition
                                            height: parent.height
                                            radius: 2
                                            color: Theme.accent
                                        }
                                    }
                                    handle: Rectangle {
                                        x: traySpacingSlider.visualPosition * (traySpacingSlider.width - width)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 10
                                        height: 10
                                        radius: 5
                                        color: Theme.accent
                                    }
                                }

                                Text {
                                    width: 100
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Math.round(traySpacingSlider.value) + " px"
                                    color: Theme.glassTextDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            Text {
                                text: "Countdown widget"
                                color: Theme.accent
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }

                            TextSettingRow {
                                width: parent.width
                                title: "Target date"
                                subtitle: "2027-05-04 09:00 · monday · +30d"
                                value: ShellPrefs.countdownTarget
                                onApplied: function(v) { ShellPrefs.countdownTarget = v; }
                            }

                            TextSettingRow {
                                width: parent.width
                                title: "Icon"
                                subtitle: "Nerd Font glyph (empty = none)"
                                value: ShellPrefs.countdownIcon
                                onApplied: function(v) { ShellPrefs.countdownIcon = v; }
                            }

                            TextSettingRow {
                                width: parent.width
                                title: "Title"
                                subtitle: "Shown before the remaining time"
                                value: ShellPrefs.countdownTitle
                                onApplied: function(v) { ShellPrefs.countdownTitle = v; }
                            }

                            SettingRow {
                                width: parent.width
                                title: "Show title on bar"
                                subtitle: "Off = pill shows only icon and time"
                                checked: ShellPrefs.showCountdownTitle
                                onToggled: function(on) { ShellPrefs.showCountdownTitle = on; }
                            }

                            PickerField {
                                width: parent.width
                                title: "Format"
                                subtitle: "Remaining-time format"
                                value: ShellPrefs.countdownFormat
                                options: ["{total-d}d", "{dd}d {HH}:{MM}:{SS}",
                                    "{d}d {H}h {M}m {S}s", "{d}d {H}h",
                                    "{w}w {d}d", "{total-h}h", "{HH}:{MM}:{SS}"]
                                onPicked: function(v) { ShellPrefs.countdownFormat = v; }
                            }

                            Text {
                                text: "Widget order"
                                color: Theme.accent
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }

                            Text {
                                text: "Left side"
                                color: Theme.glassTextDim
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }

                            Repeater {
                                model: ShellPrefs.leftOrder
                                delegate: Item {
                                    required property string modelData

                                    width: parent.width
                                    height: 40

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: win.widgetLabel(modelData)
                                        color: Theme.glassText
                                        font.family: Theme.fontUi
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }

                                    Row {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6

                                        ActionButton {
                                            width: 40
                                            height: 36
                                            label: "↑"
                                            onClicked: ShellPrefs.moveWidget(modelData, -1)
                                        }
                                        ActionButton {
                                            width: 40
                                            height: 36
                                            label: "↓"
                                            onClicked: ShellPrefs.moveWidget(modelData, 1)
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "Right side"
                                color: Theme.glassTextDim
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }

                            Repeater {
                                model: ShellPrefs.rightOrder
                                delegate: Item {
                                    required property string modelData

                                    width: parent.width
                                    height: 40

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: win.widgetLabel(modelData)
                                        color: Theme.glassText
                                        font.family: Theme.fontUi
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }

                                    Row {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6

                                        ActionButton {
                                            width: 40
                                            height: 36
                                            label: "↑"
                                            onClicked: ShellPrefs.moveWidget(modelData, -1)
                                        }
                                        ActionButton {
                                            width: 40
                                            height: 36
                                            label: "↓"
                                            onClicked: ShellPrefs.moveWidget(modelData, 1)
                                        }
                                    }
                                }
                            }
                        }

                        // ── System ─────────────────────────────
                        Column {
                            width: parent.width
                            spacing: 2
                            visible: ShellPrefs.page === 3

                            Text {
                                text: "System"
                                color: Theme.glassText
                                font.family: Theme.fontUi
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }

                            SettingRow {
                                width: parent.width
                                title: "Wi-Fi"
                                subtitle: win.netSubtitle()
                                checked: Networking.wifiEnabled
                                onToggled: function(on) { Networking.wifiEnabled = on; }
                            }

                            SettingRow {
                                width: parent.width
                                title: "Bluetooth"
                                subtitle: win.btSubtitle()
                                checked: win.btAdapter ? win.btAdapter.enabled : false
                                disabled: !win.btAdapter
                                onToggled: function(on) { if (win.btAdapter) win.btAdapter.enabled = on; }
                            }

                            SettingRow {
                                width: parent.width
                                title: "Do not disturb"
                                subtitle: NotifyState.dnd ? "Notifications are held" : "Notifications show popups"
                                checked: NotifyState.dnd
                                onToggled: function(on) { NotifyState.dnd = on; }
                            }

                            Item {
                                width: parent.width
                                height: 52

                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 190
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: "Power mode"
                                        color: Theme.glassText
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: win.powerProfileName()
                                        color: Theme.glassTextDim
                                        font.family: Theme.fontUi
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }

                                ActionButton {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 150
                                    label: "Cycle profile"
                                    onClicked: win.cycleProfile()
                                }
                            }

                            Item {
                                width: parent.width
                                height: 92

                                Column {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    width: parent.width
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: "Media"
                                        color: Theme.glassText
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: win.mediaSubtitle()
                                        color: Theme.glassTextDim
                                        font.family: Theme.fontUi
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }

                                Row {
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    spacing: 8

                                    ActionButton {
                                        width: 110
                                        label: "Previous"
                                        onClicked: MediaState.previous()
                                    }
                                    ActionButton {
                                        width: 130
                                        label: "Play / Pause"
                                        onClicked: MediaState.togglePlaying()
                                    }
                                    ActionButton {
                                        width: 110
                                        label: "Next"
                                        onClicked: MediaState.next()
                                    }
                                }
                            }
                        }

                        // ── Session ────────────────────────────
                        Column {
                            width: parent.width
                            spacing: 10
                            visible: ShellPrefs.page === 4

                            Text {
                                text: "Session"
                                color: Theme.glassText
                                font.family: Theme.fontUi
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }

                            Grid {
                                width: parent.width
                                columns: 2
                                spacing: 10

                                ActionButton {
                                    width: (parent.width - 10) / 2
                                    label: "Lock"
                                    onClicked: {
                                        ShellPrefs.closePanel();
                                        LockState.lock();
                                    }
                                }
                                ActionButton {
                                    width: (parent.width - 10) / 2
                                    label: "Suspend"
                                    onClicked: {
                                        ShellPrefs.closePanel();
                                        PowerState.run("sleep");
                                    }
                                }
                                ActionButton {
                                    width: (parent.width - 10) / 2
                                    label: "Restart"
                                    onClicked: {
                                        ShellPrefs.closePanel();
                                        PowerState.run("reboot");
                                    }
                                }
                                ActionButton {
                                    width: (parent.width - 10) / 2
                                    label: "Shut down"
                                    danger: true
                                    onClicked: {
                                        ShellPrefs.closePanel();
                                        PowerState.run("shutdown");
                                    }
                                }
                                ActionButton {
                                    width: (parent.width - 10) / 2
                                    label: "Log out"
                                    danger: true
                                    onClicked: {
                                        ShellPrefs.closePanel();
                                        PowerState.run("logout");
                                    }
                                }
                            }

                            Text {
                                text: "About this shell"
                                color: Theme.glassText
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                font.weight: Font.Bold
                            }

                            InfoRow {
                                width: parent.width
                                label: "Current wallpaper"
                                value: win.wallpaperName()
                            }
                            InfoRow {
                                width: parent.width
                                label: "Appearance"
                                value: NightLightState.darkMode ? "Dark" : "Light"
                                + (NightLightState.enabled
                                    ? " · night light " + Math.round(NightLightState.temperature) + "K"
                                    : "")
                            }
                            InfoRow {
                                width: parent.width
                                label: "Notifications"
                                value: NotifyState.dnd ? "Do not disturb on" : "Popups on"
                            }
                            InfoRow {
                                width: parent.width
                                label: "Bar widgets enabled"
                                value: ShellPrefs.enabledWidgetCount()
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Helpers ────────────────────────────────────────────────

    /* ── GNOME settings (gsettings) ─────────────────────────── */

    Process {
        id: gloader
        command: ["gsettings", "list-recursively", "org.gnome.desktop.interface"]
        stdout: StdioCollector {
            onStreamFinished: win.parseGSettings(text)
        }
    }

    Process {
        id: gsetter
    }

    // Rewrites the font families in the Matugen template; on exit the theme
    // is regenerated from the current wallpaper (WallpaperState.apply runs
    // matugen + hyprctl reload config-only).
    Process {
        id: fontApplier
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: {
            if (WallpaperState.current) WallpaperState.apply(WallpaperState.current);
        }
    }

    Process {
        id: fontLister
        command: ["fc-list", ":", "family"]
        stdout: StdioCollector {
            onStreamFinished: win.parseFontFamilies(text)
        }
    }

    Process {
        id: themeLister
        command: ["sh", "-c",
            "for d in \"$HOME/.icons\"/* \"$HOME/.local/share/icons\"/* /usr/share/icons/*; do [ -f \"$d/index.theme\" ] && echo \"icon:$(basename \"$d\")\"; done; "
            + "for d in \"$HOME/.themes\"/* /usr/share/themes/*; do { [ -d \"$d/gtk-3.0\" ] || [ -d \"$d/gtk-4.0\" ]; } && echo \"gtk:$(basename \"$d\")\"; done; "
            + "for d in \"$HOME/.icons\"/* \"$HOME/.local/share/icons\"/* /usr/share/icons/*; do [ -d \"$d/cursors\" ] && echo \"cursor:$(basename \"$d\")\"; done; "
            + "true"]
        stdout: StdioCollector {
            onStreamFinished: win.parseThemeLists(text)
        }
    }

    function refreshGSettings() {
        // Setting running=true on an already-running Process is a no-op;
        // guard so repeated opens don't queue phantom restarts.
        if (!gloader.running) gloader.running = true;
        if (!fontLister.running) fontLister.running = true;
        if (!themeLister.running) themeLister.running = true;
    }

    function parseFontFamilies(text) {
        var seen = {};
        var out = [];
        var lines = String(text || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var parts = lines[i].split(",");
            for (var j = 0; j < parts.length; j++) {
                var name = parts[j].trim();
                if (name !== "" && !seen[name]) {
                    seen[name] = true;
                    out.push(name);
                }
            }
        }
        out.sort();
        win.fontFamilies = out;
    }

    function parseThemeLists(text) {
        var icons = [];
        var gtks = [];
        var cursors = [];
        var seen = {};
        var lines = String(text || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            var colon = line.indexOf(":");
            if (colon < 0) continue;
            var kind = line.slice(0, colon);
            var name = line.slice(colon + 1).trim();
            if (name === "" || seen[line]) continue;
            seen[line] = true;
            if (kind === "icon") icons.push(name);
            else if (kind === "gtk") gtks.push(name);
            else if (kind === "cursor") cursors.push(name);
        }
        icons.sort();
        gtks.sort();
        cursors.sort();
        win.iconThemes = icons;
        win.gtkThemes = gtks;
        win.cursorThemes = cursors;
    }

    function gset(schema, key, valueText) {
        if (gsetter.running) gsetter.running = false;
        gsetter.command = ["gsettings", "set", schema, key, valueText];
        gsetter.running = true;
    }

    function gsetString(key, value) {
        var escaped = String(value).replace(/\\/g, "\\\\").replace(/'/g, "\\'");
        win.gset("org.gnome.desktop.interface", key, "'" + escaped + "'");
    }

    function gsetBool(key, on) {
        win.gset("org.gnome.desktop.interface", key, on ? "true" : "false");
    }

    function gsetInt(key, value) {
        win.gset("org.gnome.desktop.interface", key, String(Math.round(value)));
    }

    function gsetDouble(key, value) {
        win.gset("org.gnome.desktop.interface", key, String(value));
    }

    function gUnquote(value) {
        var v = String(value || "").trim();
        if (v.length >= 2 && v.charAt(0) === "'" && v.charAt(v.length - 1) === "'") {
            return v.slice(1, -1).replace(/\\'/g, "'").replace(/\\\\/g, "\\");
        }
        return v;
    }

    function parseGSettings(text) {
        var lines = String(text || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            if (line === "") continue;
            var firstSpace = line.indexOf(" ");
            if (firstSpace < 0) continue;
            var rest = line.slice(firstSpace + 1);
            var secondSpace = rest.indexOf(" ");
            if (secondSpace < 0) continue;
            var key = rest.slice(0, secondSpace);
            var raw = rest.slice(secondSpace + 1).trim();
            if (key === "font-name") win.gUiFont = win.gUnquote(raw);
            else if (key === "monospace-font-name") win.gMonoFont = win.gUnquote(raw);
            else if (key === "document-font-name") win.gDocFont = win.gUnquote(raw);
            else if (key === "icon-theme") win.gIconTheme = win.gUnquote(raw);
            else if (key === "gtk-theme") win.gGtkTheme = win.gUnquote(raw);
            else if (key === "cursor-theme") win.gCursorTheme = win.gUnquote(raw);
            else if (key === "accent-color") win.gAccent = win.gUnquote(raw);
            else if (key === "cursor-size") win.gCursorSize = parseInt(raw) || 24;
            else if (key === "text-scaling-factor") win.gTextScaling = parseFloat(raw) || 1.0;
            else if (key === "enable-animations") win.gAnimations = raw === "true";
            else if (key === "show-battery-percentage") win.gBatteryPct = raw === "true";
            else if (key === "clock-format") win.gClock24 = win.gUnquote(raw) === "24h";
            else if (key === "clock-show-weekday") win.gClockWeekday = raw === "true";
            else if (key === "clock-show-date") win.gClockDate = raw === "true";
        }
    }

    // "Quicksand Medium 12 @wght=500" -> "Quicksand"
    function fontFamilyOf(value) {
        var v = String(value || "").trim().replace(/@.*$/, "");
        var tokens = v.split(/\s+/);
        var styles = ["regular", "bold", "italic", "oblique", "medium", "light",
            "semibold", "demibold", "heavy", "black", "thin", "extralight",
            "condensed", "expanded", "normal", "book", "roman"];
        while (tokens.length > 1) {
            var last = tokens[tokens.length - 1].toLowerCase();
            if (/^\d+(\.\d+)?$/.test(last) || styles.indexOf(last) >= 0) tokens.pop();
            else break;
        }
        return tokens.join(" ");
    }

    function applyShellFonts(uiFamily, monoFamily) {
        // Stop first: changing command on a running Process is ignored and
        // running=true would not restart it, so a second pick in quick
        // succession was lost (and the first run themed with stale fonts).
        if (fontApplier.running) fontApplier.running = false;
        fontApplier.command = [
            "python3",
            Quickshell.env("HOME") + "/.config/quickshell/apply-fonts.py",
            Quickshell.env("HOME") + "/.config/matugen/templates/quickshell.qml",
            uiFamily || "",
            monoFamily || ""
        ];
        fontApplier.running = true;
    }

    // Trailing size/style suffix of a GNOME font string (" 12 @wght=500"),
    // preserved when only the family is picked from the list.
    function fontSuffix(value) {
        var tokens = String(value || "").trim().split(/\s+/);
        for (var i = 0; i < tokens.length; i++) {
            if (/^\d+(\.\d+)?$/.test(tokens[i])) {
                return " " + tokens.slice(i).join(" ");
            }
        }
        return " 11";
    }

    function applyInterfaceFont(value) {
        var v = String(value || "").trim();
        if (v === "") return;
        win.gUiFont = v;
        win.gsetString("font-name", v);
        var family = win.fontFamilyOf(v);
        if (family !== "") win.applyShellFonts(family, "");
    }

    function applyMonoFont(value) {
        var v = String(value || "").trim();
        if (v === "") return;
        win.gMonoFont = v;
        win.gsetString("monospace-font-name", v);
        var family = win.fontFamilyOf(v);
        // The shell's icons are private-use glyphs in the mono font, so only
        // Nerd Font families may replace the shell mono font.
        if (family.toLowerCase().indexOf("nerd font") >= 0) {
            win.applyShellFonts("", family);
        }
    }

    function widgetLabel(key) {
        switch (key) {
        case "quick": return "Control centre button";
        case "updates": return "Updates";
        case "media": return "Now playing";
        case "tray": return "System tray";
        case "countdown": return "Countdown";
        case "weather": return "Weather";
        case "battery": return "Battery";
        case "disk": return "Disk";
        case "bluetooth": return "Bluetooth";
        case "audio": return "Audio";
        case "network": return "Network";
        case "bell": return "Notifications";
        case "clock": return "Clock";
        default: return key;
        }
    }

    function netSubtitle() {
        if (!Networking.wifiEnabled) return "Off";
        var devs = Networking.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].connected && devs[i].network) return devs[i].network.name || "Connected";
        }
        return "On";
    }

    function btSubtitle() {
        if (!win.btAdapter) return "No Bluetooth adapter";
        if (!win.btAdapter.enabled) return "Off";
        var connected = 0;
        var devs = win.btAdapter.devices.values;
        for (var i = 0; i < devs.length; i++) if (devs[i].connected) connected++;
        return connected > 0 ? connected + " connected" : "On";
    }

    function mediaSubtitle() {
        var player = MediaState.activePlayer();
        if (!player) return "Nothing playing";
        var title = player.trackTitle || "Unknown title";
        return title + (player.trackArtist ? " · " + player.trackArtist : "");
    }

    function wallpaperName() {
        if (!WallpaperState.current) return "—";
        var parts = WallpaperState.current.split("/");
        return parts[parts.length - 1] || WallpaperState.current;
    }

    function shuffleWallpaper() {
        var list = WallpaperState.wallpapers;
        if (!list || list.length === 0) return;
        ShellPrefs.closePanel();
        var idx = Math.floor(Math.random() * list.length);
        WallpaperState.applyName(list[idx]);
    }

    function powerProfileName() {
        if (PowerProfiles.profile === PowerProfile.PowerSaver) return "Power saver";
        if (PowerProfiles.profile === PowerProfile.Performance) return "Performance";
        return "Balanced";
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

    // ── Row components ─────────────────────────────────────────

    component SettingRow: Item {
        id: settingRow

        property string title: ""
        property string subtitle: ""
        property bool checked: false
        property bool disabled: false
        signal toggled(bool on)

        height: 52
        opacity: settingRow.disabled ? 0.55 : 1.0

        Column {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 64
            spacing: 1

            Text {
                width: parent.width
                text: settingRow.title
                color: Theme.glassText
                font.family: Theme.fontUi
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: settingRow.subtitle
                visible: text !== ""
                color: Theme.glassTextDim
                font.family: Theme.fontUi
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        ToggleSwitch {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: settingRow.checked
            disabled: settingRow.disabled
            onToggled: function(on) { settingRow.toggled(on); }
        }
    }

    component ActionButton: Surface {
        id: actionButton

        property string label: ""
        property bool danger: false
        signal clicked()

        height: 42
        radius: 12
        hovered: buttonMouse.containsMouse
        tint: Theme.glass

        Text {
            anchors.centerIn: parent
            text: actionButton.label
            color: actionButton.danger ? Theme.m3Error : Theme.glassText
            font.family: Theme.fontUi
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: actionButton.clicked()
        }
    }

    component InfoRow: Item {
        id: infoRow

        property string label: ""
        property string value: ""

        height: 34

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 190
            text: infoRow.label
            color: Theme.glassTextDim
            font.family: Theme.fontUi
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 200
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: infoRow.value
            color: Theme.glassText
            font.family: Theme.fontUi
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
    }
}
