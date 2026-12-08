import QtQuick
import Quickshell

/*
 * The panel's shared pill. Built on Surface so every pill shares the same
 * glass tint, hairline border, hover lift and Matugen tooltip.
 *
 * Modules override `label`, `tooltip` and `stateClass`; the Go-module ports
 * only produce text + tooltip, so they all render through this one component.
 */
Surface {
    id: root

    property string label: ""
    property string tooltip: ""
    property string stateClass: ""
    property string textFont: Theme.fontUi
    property int textSize: 14
    property bool textBold: false
    property bool keepVisible: true
    property var icon: null

    property real glow: 0
    property bool breathing: false
    property alias mouseArea: mouse

    // Fixed-width mode: a module that animates between two widths (e.g. the
    // volume slider) can drive these directly instead of implicitWidth.
    property int fixedWidth: -1
    property int fixedHeight: -1

    signal clicked(var event)
    signal wheeled(var event)

    implicitWidth: root.fixedWidth > 0 ? root.fixedWidth : content.implicitWidth + 20
    implicitHeight: root.fixedHeight > 0 ? root.fixedHeight : Theme.panelHeight
    hovered: mouse.containsMouse
    visible: root.keepVisible || root.label !== ""

    Item {
        id: content
        anchors.centerIn: parent
        implicitWidth: iconItem.visible ? iconItem.implicitWidth + (labelText.visible ? 6 + labelText.implicitWidth : 0) : labelText.implicitWidth
        implicitHeight: Math.max(labelText.implicitHeight, iconItem.implicitHeight)

        Text {
            id: iconItem
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon ? root.icon : ""
            visible: text !== ""
            color: root.stateColor()
            font.family: Theme.fontMono
            font.pixelSize: root.textSize + 1
        }

        Text {
            id: labelText
            anchors.left: iconItem.visible ? iconItem.right : parent.left
            anchors.leftMargin: iconItem.visible && labelText.visible ? 6 : 0
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            // An empty label must not reserve its 6px icon gap: icon-only
            // pills (the CachyOS mark) otherwise look off-centre.
            visible: root.label !== ""
            color: root.stateColor()
            font.family: root.textFont
            font.pixelSize: root.textSize
            font.weight: root.textBold ? Font.Bold : Font.DemiBold
        }
    }

    // Glow is a soft accent halo behind the pill content (updates/error cues).
    Rectangle {
        anchors.centerIn: parent
        width: parent.width + 10
        height: parent.height + 6
        radius: Theme.pillRadius + 4
        color: "transparent"
        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35 * root.glow)
        border.width: 1
        visible: root.glow > 0.01
        z: -1
    }

    function stateColor() {
        if (root.stateClass === "error" || root.stateClass === "many" ||
            root.stateClass === "overdue") return Theme.m3Error;
        if (root.stateClass === "none" || root.stateClass === "empty") return Theme.glassTextDim;
        if (root.stateClass === "active" || root.stateClass === "soon" ||
            root.stateClass === "some") return Theme.accent;
        return Theme.glassText;
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: function(m) { root.clicked(m); }
        onWheel: function(w) { root.wheeled(w); }
    }

    TooltipPopup {
        anchorItem: root
        tipText: root.tooltip
        show: mouse.containsMouse && root.tooltip !== ""
        mono: root.tooltip.indexOf("╭") === 0
    }
}