import QtQuick
import Quickshell

/*
 * TrayModule.qml
 *
 * The bar's tray pill: a glass Surface wrapping the inline TrayRow, in its
 * original position at the start of the right-hand group.
 */
Surface {
    id: root

    implicitWidth: row.implicitWidth + 16
    implicitHeight: Theme.panelHeight
    visible: row.visible

    TrayRow {
        id: row
        anchors.centerIn: parent
    }
}