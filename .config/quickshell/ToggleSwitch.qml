import QtQuick

/*
 * ToggleSwitch.qml
 *
 * Small on/off toggle styled with Matugen colours: base07 track when on,
 * base02 when off.
 *
 *   ToggleSwitch {
 *       checked: Networking.wifiEnabled
 *       onToggled: function(on) { Networking.wifiEnabled = on; }
 *   }
 */
Item {
    id: root

    property bool checked: false
    property bool disabled: false

    signal toggled(bool on)

    implicitWidth: 40
    implicitHeight: 22

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.accent : Theme.glassRaised
        border.color: root.disabled ? Theme.glassTextDim : Theme.glassBorder
        border.width: 1

        Behavior on color { ColorAnimation { duration: 140 } }

        Rectangle {
            id: thumb
            width: parent.height - 6
            height: parent.height - 6
            radius: width / 2
            x: root.checked ? parent.width - width - 3 : 3
            y: 3
            color: Theme.glass

            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: !root.disabled
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            // Do NOT assign root.checked here: every caller binds it
            // (checked: Networking.wifiEnabled, …) and a QML assignment
            // destroys that binding for good — external changes would
            // never reflect again. Emit the request; the caller's binding
            // drives `checked` (and snaps back if the write is rejected).
            root.toggled(!root.checked);
        }
    }
}
