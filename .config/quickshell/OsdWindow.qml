import QtQuick
import Quickshell
import Quickshell.Wayland

/*
 * OsdWindow.qml
 *
 * The top-centre OSD stack: volume/media on the left of the row, keyboard
 * state (caps lock / layout) on the right. One surface per screen; it only
 * maps while something is animating, so it costs nothing when idle.
 *
 * Ignore-exclusion + a Top-layer surface: the OSD never reserves space and is
 * never clipped by the bar. The namespace matches the blur rule in rules.lua.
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
    margins {
        top: 42
    }
    implicitHeight: 56
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    visible: volumeAnim > 0.01 || mediaAnim > 0.01 || keyboardAnim > 0.01

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-osd"

    property real volumeAnim: 0
    property real mediaAnim: 0
    property real keyboardAnim: 0

    Behavior on volumeAnim { NumberAnimation { duration: 160 } }
    Behavior on mediaAnim { NumberAnimation { duration: 160 } }
    Behavior on keyboardAnim { NumberAnimation { duration: 160 } }

    Component.onCompleted: {
        volumeAnim = OsdState.active ? 1 : 0;
        mediaAnim = OsdState.mediaActive ? 1 : 0;
        keyboardAnim = OsdState.keyboardActive ? 1 : 0;
    }

    Connections {
        target: OsdState
        function onActiveChanged() { win.volumeAnim = OsdState.active ? 1 : 0; }
        function onMediaActiveChanged() { win.mediaAnim = OsdState.mediaActive ? 1 : 0; }
        function onKeyboardActiveChanged() { win.keyboardAnim = OsdState.keyboardActive ? 1 : 0; }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // ── Volume ────────────────────────────────────────────
        Surface {
            width: 264
            height: 40
            radius: 14
            raised: true
            opacity: win.volumeAnim
            visible: win.volumeAnim > 0.01

            Row {
                anchors.centerIn: parent
                spacing: 10

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        if (OsdState.muted || OsdState.volume <= 0.001) return "󰝟";
                        if (OsdState.volume < 0.34) return "󰕿";
                        if (OsdState.volume < 0.67) return "󰖀";
                        return "󰕾";
                    }
                    color: OsdState.muted ? Theme.glassTextDim : Theme.glassText
                    font.family: Theme.fontMono
                    font.pixelSize: 17
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 150
                    height: 6
                    radius: 3
                    color: Theme.glassBorder

                    Rectangle {
                        width: parent.width * Math.min(OsdState.volume, 1)
                        height: parent.height
                        radius: 3
                        color: OsdState.muted ? Theme.glassTextDim : Theme.accent
                        Behavior on width { NumberAnimation { duration: 90 } }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    text: Math.round(OsdState.volume * 100) + "%"
                    color: Theme.glassText
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    font.weight: Font.Bold
                }
            }
        }

        // ── Media ─────────────────────────────────────────────
        Surface {
            width: 300
            height: 40
            radius: 14
            raised: true
            opacity: win.mediaAnim
            visible: win.mediaAnim > 0.01

            Row {
                anchors.centerIn: parent
                spacing: 10

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: OsdState.mediaPlaying ? "󰏤" : "󰐊"
                    color: Theme.accent
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 248
                    text: (OsdState.mediaTitle || "Unknown title")
                        + (OsdState.mediaArtist !== "" ? " — " + OsdState.mediaArtist : "")
                    color: Theme.glassText
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }
        }

        // ── Keyboard state ────────────────────────────────────
        Surface {
            width: keyboardLabel.implicitWidth + 28
            height: 40
            radius: 14
            raised: true
            opacity: win.keyboardAnim
            visible: win.keyboardAnim > 0.01

            Text {
                id: keyboardLabel
                anchors.centerIn: parent
                text: OsdState.keyboardGlyph
                color: OsdState.capsLock ? Theme.accent : Theme.glassText
                font.family: Theme.fontUi
                font.pixelSize: 12
                font.weight: Font.Bold
            }
        }
    }
}