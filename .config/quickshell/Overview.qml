import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "Ui.js" as Ui

/*
 * Overview.qml
 *
 * Window overview (expoé), built in-shell rather than by a compositor plugin:
 * a fullscreen overlay listing every Hyprland toplevel as a card, with the
 * focused one highlighted.
 *
 * Live thumbnails: Hyprland exposes the wayland handle for each toplevel, and
 * Quickshell can capture it with ScreencopyView. That is the expensive part
 * (one capture per window), so it is opt-in per card and stops the moment the
 * overview closes — thumbnails are a preview, not a persistent mirror.
 *
 * Controls (keyboard focus is grabbed while open):
 *   ←/→ or h/l   move the selection
 *   Enter/Space  focus the selected window (and switch workspace)
 *   Esc          close
 *
 * Opening it usually means the user wants the keyboard, so the first card is
 * focused for keyboard navigation as soon as the overlay maps.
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
    focusable: OverviewState.open
    visible: win.anim > 0.01

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-overview"

    property bool open: OverviewState.open
    property real anim: 0
    Behavior on anim { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    onOpenChanged: win.anim = win.open ? 1 : 0

    property var toplevels: {
        var list = Hyprland.toplevels.values;
        var out = [];
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].title !== "") out.push(list[i]);
        }
        return out;
    }

    // Keyboard.
    Item {
        anchors.fill: parent
        enabled: OverviewState.open
        focus: OverviewState.open
        Keys.onPressed: function(event) {
            var n = win.toplevels.length;
            if (event.key === Qt.Key_Escape) {
                OverviewState.close();
                event.accepted = true;
                return;
            }
            if (n === 0) return;
            if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                OverviewState.selected = Math.max(0, OverviewState.selected - 1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                OverviewState.selected = Math.min(n - 1, OverviewState.selected + 1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                       || event.key === Qt.Key_Space) {
                win.activate(win.toplevels[OverviewState.selected]);
                event.accepted = true;
            }
        }
    }

    // Dim + blur backdrop.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45 * win.anim)
    }

    MouseArea {
        anchors.fill: parent
        enabled: OverviewState.open
        onClicked: OverviewState.close()
    }

    // ── Card row ─────────────────────────────────────────────
    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 120, 1500)
        spacing: 18
        opacity: win.anim

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: win.toplevels.length === 0
                ? "No windows" : win.toplevels.length + (win.toplevels.length === 1
                    ? " window" : " windows")
            color: Qt.rgba(1, 1, 1, 0.75)
            font.family: Theme.fontUi
            font.pixelSize: 14
            font.weight: Font.Bold
        }

        Flickable {
            id: flick
            width: parent.width
            height: Math.min(parent.parent.height - 260, 420)
            contentWidth: Math.max(width, cardRow.implicitWidth)
            contentHeight: height
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Row {
                id: cardRow
                // Centre the row when the cards fit; only the Flickable scrolls
                // once they overflow, so a two-window overview is not pinned to
                // the far left of the screen.
                x: Math.max(0, (parent.width - implicitWidth) / 2)
                width: implicitWidth
                height: parent.height
                spacing: 16

                Repeater {
                    model: win.toplevels
                    delegate: Rectangle {
                        required property var modelData
                        required property int index

                        property bool selected: index === OverviewState.selected
                        property bool focused: modelData.activated === true

                        width: 260
                        height: 176
                        radius: 14
                        color: Qt.rgba(0.1, 0.08, 0.13, 0.92)
                        border.width: selected ? 2 : 1
                        border.color: selected ? Theme.accent
                            : (focused ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(1, 1, 1, 0.14))
                        scale: selected ? 1.02 : 1.0
                        Behavior on scale { NumberAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        // Thumbnail. Captured only while the overview is up.
                        ScreencopyView {
                            id: thumb
                            anchors.fill: parent
                            anchors.margins: 6
                            anchors.bottomMargin: 34
                            clip: true
                            captureSource: OverviewState.open ? modelData.wayland : null
                            live: false
                            paintCursor: false
                            visible: hasContent
                        }

                        // Placeholder before/without a frame.
                        Text {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -10
                            visible: !thumb.visible
                            text: "󰖯"
                            color: Qt.rgba(1, 1, 1, 0.22)
                            font.family: Theme.fontMono
                            font.pixelSize: 30
                        }

                        // Title strip. The app id is the reliable identifier;
                        // the title can be empty for some clients.
                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 10
                            height: 24
                            text: (modelData.lastIpcObject && modelData.lastIpcObject.class)
                                ? modelData.lastIpcObject.class.split(".").pop()
                                : (modelData.wayland && modelData.wayland.appId) || ""
                            elide: Text.ElideRight
                            color: Qt.rgba(1, 1, 1, 0.85)
                            font.family: Theme.fontUi
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: OverviewState.selected = index
                            onClicked: win.activate(modelData)
                        }
                    }
                }
            }
        }
    }

    // ── Actions ──────────────────────────────────────────────

    // Keyboard selection must stay on screen: scroll the Flickable so the
    // selected card is visible (card width 260 + spacing 16, offset by the
    // row's centring x when everything fits).
    function ensureSelectedVisible() {
        var x = cardRow.x + OverviewState.selected * 276;
        var maxX = Math.max(0, flick.contentWidth - flick.width);
        var target = flick.contentX;
        if (x < target) target = x;
        else if (x + 260 > target + flick.width) target = x + 260 - flick.width;
        flick.contentX = Math.max(0, Math.min(maxX, target));
    }

    Connections {
        target: OverviewState
        function onSelectedChanged() { win.ensureSelectedVisible(); }
    }

    onToplevelsChanged: {
        // Windows can close while the overview is open; an out-of-range
        // selection made Enter activate(undefined) and just close.
        if (OverviewState.selected >= toplevels.length)
            OverviewState.selected = Math.max(0, toplevels.length - 1);
    }

    function activate(tl) {
        if (!tl) { OverviewState.close(); return; }
        // Hyprland 0.55+ with a Lua config parses dispatch strings as Lua, so
        // the old "focuswindow address:…" form is a syntax error. hl.dsp is the
        // Lua dispatcher table; `address` is passed as a field.
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + tl.address + "\" })");
        } else {
            Hyprland.dispatch("focuswindow address:" + tl.address);
        }
        OverviewState.close();
    }
}