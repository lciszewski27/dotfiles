import QtQuick
import Quickshell
import Quickshell.Wayland

/*
 * WallpaperPicker.qml
 *
 * A window-picker style selection menu.
 *
 * Layout is deliberately the language of a window switcher rather than a file
 * browser: large previews in a horizontal strip, the focused one scaled up and
 * outlined in the accent, the filename under each. The current wallpaper starts
 * focused and every arrow key / hover moves the selection without applying it —
 * which is the point of a picker as opposed to a grid of buttons that fire on
 * click. Enter (or a click) applies and closes; Esc closes.
 *
 * Opened with `qs ipc call wallpaper toggle` (SUPER+W). One instance per
 * screen, all bound to WallpaperState.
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
    // Keyboard focus while open so arrows/Enter/Esc work (same requirement as
    // the polkit prompt: layer-shell key delivery needs it).
    focusable: true
    visible: win.anim > 0.01

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-wallpaper"

    property bool opened: WallpaperState.open
    property real anim: 0
    Behavior on anim { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
    onOpenedChanged: {
        win.anim = win.opened ? 1 : 0;
        if (win.opened) win.selectCurrent();
    }

    // Keyboard cursor. Kept as an index, not the name, so a refresh that
    // reorders the list does not silently select a different image.
    property int selected: 0
    readonly property int cardW: 300
    readonly property int cardH: 200
    readonly property int gap: 18
    // The column hugs the strip instead of always being 1100px wide: with a
    // fixed width the header/footer floated far away from a short strip of
    // previews, so the picker looked scattered instead of centred. It grows
    // to the full 1100px once there are enough wallpapers to scroll.
    readonly property int stripWidth: {
        var n = WallpaperState.wallpapers.length;
        return n === 0 ? 320 : n * cardW + (n - 1) * gap;
    }
    readonly property int columnWidth: Math.max(320, Math.min(1100, win.stripWidth))

    // Centre the strip on the current wallpaper. Called on open and again
    // when the asynchronous directory listing lands (toggle() refreshes the
    // list only after the open flag flips, so the current image may not be
    // in `wallpapers` yet when onOpenedChanged first runs).
    function selectCurrent() {
        var idx = 0;
        for (var i = 0; i < WallpaperState.wallpapers.length; i++) {
            if (WallpaperState.isCurrent(WallpaperState.wallpapers[i])) { idx = i; break; }
        }
        win.selected = idx;
        // Defer: on the wallpapers-changed path the delegates (and therefore
        // contentWidth) may not have been laid out yet.
        Qt.callLater(function() {
            selectorFlick.contentX = win.offsetFor(win.selected);
        });
    }

    function offsetFor(i) {
        // Centre the focused card in the strip, clamped to the scrollable
        // range. Without the clamp, centring the last card of a strip that
        // fits the viewport pushed contentX past the end and cut the first
        // cards off on the left.
        var maxX = Math.max(0, selectorFlick.contentWidth - selectorFlick.width);
        var x = i * (cardW + gap) - (selectorFlick.width - cardW) / 2;
        return Math.min(Math.max(0, x), maxX);
    }

    Item {
        anchors.fill: parent
        focus: WallpaperState.open
        Keys.onPressed: function(event) {
            var n = WallpaperState.wallpapers.length;
            if (event.key === Qt.Key_Escape) {
                WallpaperState.open = false;
                event.accepted = true;
                return;
            }
            if (n === 0) return;
            var s = win.selected;
            if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                s = Math.max(0, s - 1);
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                s = Math.min(n - 1, s + 1);
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                       || event.key === Qt.Key_Space) {
                WallpaperState.applyName(WallpaperState.wallpapers[s]);
                WallpaperState.open = false;
                event.accepted = true;
                return;
            } else {
                return;
            }
            win.selected = s;
            selectorFlick.contentX = win.offsetFor(s);
            event.accepted = true;
        }
    }

    // Backdrop: darker than the quick panel so the previews are the subject.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.5 * win.anim)
    }

    MouseArea {
        anchors.fill: parent
        enabled: WallpaperState.open
        onClicked: WallpaperState.open = false
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, win.columnWidth)
        spacing: 16
        opacity: win.anim

        // ── Header ─────────────────────────────────────────────
        Row {
            width: parent.width
            spacing: 10

            Column {
                width: parent.width - 34
                spacing: 1

                Text {
                    text: "Wallpaper"
                    color: Theme.glassText
                    font.family: Theme.fontUi
                    font.pixelSize: 18
                    font.weight: Font.Bold
                }

                Text {
                    width: parent.width
                    text: WallpaperState.applying
                        ? "Applying + generating theme…"
                        : "← → to preview · Enter to apply · Esc to cancel"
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
                    onClicked: WallpaperState.open = false
                }
            }
        }

        // ── Preview strip ──────────────────────────────────────
        Flickable {
            id: selectorFlick
            width: parent.width
            height: win.cardH + 44
            contentWidth: Math.max(width, strip.implicitWidth)
            contentHeight: height
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Behavior on contentX { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

            WheelHandler {
                onWheel: function(event) {
                    var n = WallpaperState.wallpapers.length;
                    if (n === 0) return;
                    var s = Math.min(n - 1, Math.max(0,
                        win.selected + (event.angleDelta.y < 0 ? 1 : -1)));
                    win.selected = s;
                    selectorFlick.contentX = win.offsetFor(s);
                }
            }

            Row {
                id: strip
                x: Math.max(0, (selectorFlick.width - implicitWidth) / 2)
                spacing: win.gap

                Repeater {
                    model: WallpaperState.wallpapers
                    delegate: Item {
                        id: card
                        required property string modelData
                        required property int index

                        property string name: modelData
                        property bool focused: index === win.selected
                        property bool current: WallpaperState.isCurrent(name)

                        width: win.cardW
                        height: win.cardH + 40

                        // Card + caption, scaled about the bottom so the row
                        // keeps a common baseline while neighbours grow.
                        Column {
                            width: parent.width
                            spacing: 8
                            anchors.bottom: parent.bottom

                            Rectangle {
                                width: parent.width
                                height: win.cardH
                                radius: 12
                                color: Theme.glassRaised
                                clip: true
                                border.width: card.focused ? 3 : 1
                                border.color: card.focused
                                    ? Theme.accent
                                    : (card.current ? Theme.glassBorder
                                        : Qt.rgba(0, 0, 0, 0))
                                // Focus lifts the card; it does not change the
                                // layout, which keeps the strip from jumping.
                                scale: card.focused ? 1.0 : 0.94
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on border.color { ColorAnimation { duration: 130 } }

                                Image {
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    mipmap: true
                                    sourceSize.width: 600
                                    source: "file://" + WallpaperState.fullPath(name)
                                    // Dim unfocused previews so the focused one
                                    // reads without needing a bigger box.
                                    opacity: card.focused ? 1 : 0.55
                                    Behavior on opacity { NumberAnimation { duration: 130 } }
                                }

                                // Current-wallpaper badge.
                                Rectangle {
                                    visible: card.current
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: 8
                                    width: badge.implicitWidth + 14
                                    height: 20
                                    radius: 10
                                    color: Theme.accent

                                    Text {
                                        id: badge
                                        anchors.centerIn: parent
                                        text: "current"
                                        color: Theme.glass
                                        font.family: Theme.fontUi
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                text: name.replace(/\.[^.]+$/, "")
                                color: card.focused ? Theme.accent : Theme.glassTextDim
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                font.weight: card.focused ? Font.Bold : Font.DemiBold
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideMiddle
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: if (containsMouse) win.selected = index
                            onClicked: {
                                WallpaperState.applyName(name);
                                WallpaperState.open = false;
                            }
                        }
                    }
                }
            }
        }

        // ── Footer: live filename + count ──────────────────────
        Row {
            width: parent.width
            spacing: 8

            Text {
                width: parent.width - countLabel.implicitWidth - 8
                text: WallpaperState.wallpapers.length === 0
                    ? "No images in " + WallpaperState.dir
                    : (WallpaperState.wallpapers[win.selected] || "")
                color: Theme.glassTextDim
                font.family: Theme.fontMono
                font.pixelSize: 11
                elide: Text.ElideMiddle
            }

            Text {
                id: countLabel
                text: WallpaperState.wallpapers.length + " images"
                color: Theme.glassTextDim
                opacity: 0.7
                font.family: Theme.fontUi
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }
        }
    }

    // The directory listing is asynchronous: when it lands after opening,
    // re-centre on the current wallpaper instead of leaving the strip at
    // whatever the (possibly empty) list produced in onOpenedChanged.
    Connections {
        target: WallpaperState
        function onWallpapersChanged() {
            if (win.opened) win.selectCurrent();
        }
    }
}