import QtQuick

/*
 * PickerField.qml
 *
 * One settings row whose value is chosen from a list (fonts, icon/GTK/
 * cursor themes). The closed state looks like the text rows in the prefs
 * panel; clicking expands an inline, scrollable list under the field.
 * Inline expansion (rather than a PopupWindow) keeps it inside the
 * panel's Flickable without layer-shell grab problems.
 */
Item {
    id: picker

    property string title: ""
    property string subtitle: ""
    property string value: ""
    property var options: []
    property bool previewFont: false
    signal picked(string v)

    property bool open: false
    readonly property int listHeight: Math.min(190,
        Math.max(34, picker.options.length * 30 + 8))

    height: 52 + (picker.open ? picker.listHeight : 0)
    Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    onOpenChanged: {
        if (picker.open) {
            picker.selectCurrent();
            Qt.callLater(function() {
                if (optionList.currentIndex >= 0)
                    optionList.positionViewAtIndex(optionList.currentIndex, ListView.Contain);
            });
        }
    }

    function selectCurrent() {
        for (var i = 0; i < picker.options.length; i++) {
            if (picker.options[i] === picker.value) {
                optionList.currentIndex = i;
                return;
            }
        }
        optionList.currentIndex = -1;
    }

    Column {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.topMargin: 8
        width: 200
        spacing: 1

        Text {
            width: parent.width
            text: picker.title
            color: Theme.glassText
            font.family: Theme.fontUi
            font.pixelSize: 13
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: picker.subtitle
            visible: text !== ""
            color: Theme.glassTextDim
            font.family: Theme.fontUi
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }

    Rectangle {
        id: button

        anchors.left: parent.left
        anchors.leftMargin: 210
        anchors.right: parent.right
        anchors.rightMargin: 118
        anchors.top: parent.top
        anchors.topMargin: 8
        height: 36
        radius: 9
        color: buttonMouse.containsMouse ? Theme.accentSoft : Theme.glassRaised
        border.width: 1
        border.color: Theme.glassBorder

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 28
            anchors.verticalCenter: parent.verticalCenter
            text: picker.value
            color: Theme.glassText
            font.family: picker.previewFont ? picker.value : Theme.fontUi
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: picker.open ? "▴" : "▾"
            color: Theme.glassTextDim
            font.family: Theme.fontUi
            font.pixelSize: 12
        }

        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: picker.open = !picker.open
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.leftMargin: 210
        anchors.right: parent.right
        anchors.rightMargin: 118
        anchors.top: button.bottom
        anchors.topMargin: 6
        height: picker.open ? picker.listHeight : 0
        radius: 10
        color: Theme.glassRaised
        border.width: 1
        border.color: Theme.glassBorder
        clip: true
        visible: picker.open

        ListView {
            id: optionList
            anchors.fill: parent
            anchors.margins: 4
            clip: true
            model: picker.options
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                required property var modelData
                required property int index

                width: ListView.view ? ListView.view.width : 0
                height: 30
                radius: 7
                color: index === optionList.currentIndex
                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                    : (optionMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent")

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData
                    color: Theme.glassText
                    font.family: picker.previewFont ? modelData : Theme.fontUi
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }

                MouseArea {
                    id: optionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        optionList.currentIndex = index;
                        picker.picked(modelData);
                        picker.open = false;
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: picker.options.length === 0
            text: "Loading…"
            color: Theme.glassTextDim
            font.family: Theme.fontUi
            font.pixelSize: 12
        }
    }
}
