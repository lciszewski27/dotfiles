import QtQuick
import Quickshell
import Quickshell.Wayland

/*
 * DimLayer.qml
 *
 * The idle-time dim overlay: a fullscreen translucent black surface, on the
 * overlay layer so it covers windows but never the lockscreen or the OSDs
 * (those declare higher namespaces only in practice — the lock surface is
 * compositor-managed and the OSD uses Top layer).
 *
 * It draws only while IdleState.dimmed and disappears the instant any input
 * is seen. There is no "click to wake" interaction: a click would land on this
 * surface rather than the window below, so it stays input-transparent and the
 * filler is a MouseArea that simply refuses events.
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
    focusable: false
    visible: IdleState.dimmed
    // Input-transparent for real: an empty input mask means the compositor
    // delivers clicks to the window below. (The header promised a refusing
    // filler MouseArea, but none existed — and a MouseArea inside this
    // surface would still swallow the click at the compositor level.)
    mask: Region {}

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-dim"

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.35
        Behavior on opacity { NumberAnimation { duration: 400 } }
    }
}