import QtQuick

/*
 * TextSettingRow.qml
 *
 * One settings row with a text field and an Apply button (used by the
 * prefs panel for free-form values such as the countdown target date,
 * icon glyph and title). Kept as a file component rather than an inline
 * component: the inline form failed to register in PrefsPanel.
 */
Item {
    id: textRow

    property string title: ""
    property string subtitle: ""
    property string value: ""
    signal applied(string v)

    // Not a binding on the TextInput (typing would destroy it, after which
    // external value changes never appeared): push external changes in.
    onValueChanged: rowInput.text = value
    Component.onCompleted: rowInput.text = value

    height: 52

    Column {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 200
        spacing: 1

        Text {
            width: parent.width
            text: textRow.title
            color: Theme.glassText
            font.family: Theme.fontUi
            font.pixelSize: 13
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: textRow.subtitle
            visible: text !== ""
            color: Theme.glassTextDim
            font.family: Theme.fontUi
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.leftMargin: 210
        anchors.right: parent.right
        anchors.rightMargin: 118
        anchors.verticalCenter: parent.verticalCenter
        height: 36
        radius: 9
        color: Theme.glassRaised
        border.width: 1
        border.color: Theme.glassBorder

        TextInput {
            id: rowInput
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.glassText
            font.family: Theme.fontUi
            font.pixelSize: 12
            clip: true
            selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g,
                                    Theme.accent.b, 0.35)
            selectedTextColor: Theme.glassText

            Keys.onReturnPressed: function(event) {
                textRow.applied(text.trim());
                event.accepted = true;
            }
            Keys.onEnterPressed: function(event) {
                textRow.applied(text.trim());
                event.accepted = true;
            }
        }
    }

    Surface {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 104
        height: 42
        radius: 12
        hovered: applyMouse.containsMouse
        tint: Theme.glass

        Text {
            anchors.centerIn: parent
            text: "Apply"
            color: Theme.glassText
            font.family: Theme.fontUi
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        MouseArea {
            id: applyMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: textRow.applied(rowInput.text.trim())
        }
    }
}
