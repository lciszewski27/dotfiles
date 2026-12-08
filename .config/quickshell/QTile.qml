import QtQuick
import Quickshell

/*
 * QTile.qml
 *
 * One tile in the Quick Settings grid. Tiles come in two shapes:
 *
 *   read-only  — show a value, click performs a fixed action
 *   toggle     — carry a live `checked` state, click flips it
 *
 * The tile owns the visual states (hover, checked, disabled) so the panel's
 * content stays a list of intent ("wifi is on") instead of styling.
 */
Surface {
    id: root

    property string glyph: ""
    property string title: ""
    property string detail: ""
    property bool checked: false
    property bool interactive: true
    property bool urgent: false

    // Single click signal: whether the tile is a toggle is the caller's
    // business (it owns the source of truth and the settle animation).
    signal clicked()

    // Height follows the content instead of a fixed 64px: the glyph row +
    // title + detail need more than 64px, so the detail text used to spill
    // past the tile's bottom edge. clip guarantees nothing can ever render
    // outside the rounded tile.
    implicitHeight: body.implicitHeight + 20
    clip: true
    radius: 14
    hovered: area.containsMouse && root.interactive
    emphasized: root.checked

    // Checked tiles lift to the raised base02 tone; the tile is the control, so
    // the digital state is carried by `emphasized` + the status dot.
    tint: Theme.glass
    tintOpacity: root.checked ? 0.85 : 0.55
    opacity: root.interactive ? 1 : 0.55

    Column {
        id: body
        anchors.fill: parent
        anchors.margins: 10
        spacing: 1

        Row {
            width: parent.width
            spacing: 6

            Text {
                text: root.glyph
                color: root.urgent ? Theme.m3Error : (root.checked ? Theme.glassText : Theme.glassTextDim)
                font.family: Theme.fontMono
                font.pixelSize: 17
                anchors.verticalCenter: parent.verticalCenter
            }

            Item { width: Math.max(0, parent.width - 40); height: 1 }

            // Small state dot instead of a full toggle: the tile itself is the
            // control, so a switch inside it would be a second hit target.
            Rectangle {
                width: 8
                height: 8
                radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: root.checked ? Theme.accent : Theme.glassBorder
                border.width: root.checked ? 0 : 1
                border.color: Theme.glassBorder
            }
        }

        Text {
            width: parent.width
            text: root.title
            color: Theme.glassText
            font.family: Theme.fontUi
            font.pixelSize: 13
            font.weight: Font.Bold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: root.detail
            visible: text !== ""
            color: Theme.glassTextDim
            font.family: Theme.fontUi
            font.pixelSize: 10
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}