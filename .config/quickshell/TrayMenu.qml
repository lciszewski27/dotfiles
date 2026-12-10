import QtQuick
import Quickshell
import Quickshell.DBusMenu

/*
 * TrayMenu.qml
 *
 * Popover renderer for a StatusNotifierItem's DBusMenu.
 *
 * QsMenuOpener subscribes to the tree and re-emits `childrenChanged` on every
 * layout update, so the Repeater below stays in sync without polling. Menus are
 * rendered flat (top level only): entries with children are shown as leaves —
 * recursive submenu rendering is not implemented, which covers the menus tray
 * apps actually export (mostly one level) but not nested submenus.
 *
 * Separators, disabled entries, checkboxes and radio items all follow the
 * QsMenu rules, so a "Dark mode ✓" item shows its state.
 */
PopupWindow {
    id: root

    required property Item anchorItem
    // The SystemTrayItem whose menu should be shown (null closes it).
    property var item: null

    signal dismissed()

    readonly property bool show: item !== null && item.hasMenu

    QsMenuOpener {
        id: opener
        menu: root.item ? root.item.menu : null
    }

    anchor {
        window: root.anchorItem.QsWindow.window
        adjustment: PopupAdjustment.SlideX
        gravity: Edges.Bottom | Edges.Right

        onAnchoring: {
            var pos = root.anchorItem.QsWindow.contentItem.mapFromItem(
                root.anchorItem,
                root.anchorItem.width - root.implicitWidth,
                root.anchorItem.height + 6
            );
            anchor.rect.x = pos.x;
            anchor.rect.y = pos.y;
        }
    }

    color: "transparent"
    implicitWidth: Math.max(180, content.implicitWidth)
    implicitHeight: content.implicitHeight
    visible: root.show && root.anim > 0.01
    // The bar is a layer-shell surface, not an xdg_surface, so Qt cannot
    // create a grabbing popup for it (the menu never appeared). A non-grabbing
    // popup still receives clicks; entries close it explicitly.
    grabFocus: false

    onClosed: if (root.show) root.dismissed()

    property real anim: 0
    Behavior on anim { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    onShowChanged: root.anim = root.show ? 1 : 0

    Surface {
        id: content
        width: root.implicitWidth
        implicitHeight: menuColumn.implicitHeight + 10
        radius: 12
        raised: true
        tintOpacity: 0.94
        opacity: root.anim
        scale: 0.97 + root.anim * 0.03
        transformOrigin: Item.Top

        MouseArea { anchors.fill: parent }

        Flickable {
            anchors.fill: parent
            anchors.margins: 5
            contentWidth: width
            contentHeight: menuColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: menuColumn
                width: parent.width
                spacing: 1

                Repeater {
                    model: opener.children
                    delegate: MenuEntry {
                        required property var modelData
                        entry: modelData
                    }
                }
            }
        }
    }

    component MenuEntry: Rectangle {
        required property var entry

        width: menuColumn.width
        height: entry.isSeparator ? 7 : 28
        radius: 7
        color: entry.isSeparator ? "transparent"
                    : (rowArea.containsMouse && entry.enabled ? Theme.accentSoft : "transparent")
        opacity: entry.enabled ? 1 : 0.45

        Rectangle {
            visible: entry.isSeparator
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            height: 1
            color: Qt.rgba(Theme.glassBorder.r, Theme.glassBorder.g, Theme.glassBorder.b, 0.6)
        }

        Row {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            visible: !entry.isSeparator

            // Check / radio column.
            Text {
                width: 13
                anchors.verticalCenter: parent.verticalCenter
                text: entry.buttonType === QsMenuButtonType.CheckBox
                    ? (entry.checkState === Qt.Checked ? "✓" : "")
                    : entry.buttonType === QsMenuButtonType.RadioButton
                        ? (entry.checkState === Qt.Checked ? "●" : "○") : ""
                color: Theme.accent
                font.family: Theme.fontUi
                font.pixelSize: 11
                font.weight: Font.Bold
            }

            Image {
                width: 14
                height: 14
                anchors.verticalCenter: parent.verticalCenter
                sourceSize.width: 14
                sourceSize.height: 14
                smooth: true
                source: entry.icon ? Quickshell.iconPath(entry.icon, "") : ""
                visible: entry.icon !== ""
            }

            Text {
                width: parent.width - (entry.icon !== "" ? 49 : 35)
                anchors.verticalCenter: parent.verticalCenter
                text: entry.text
                color: Theme.glassText
                font.family: Theme.fontUi
                font.pixelSize: 11
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: rowArea
            anchors.fill: parent
            enabled: entry.enabled && !entry.isSeparator
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            // DBusMenuItem forwards these over DBus via send*(); a plain
            // QsMenuEntry only has the signals. Use send*() when present —
            // calling both would double-trigger (e.g. toggle a checkbox
            // twice). The old `entry.opened`/`entry.closed` lines were bare
            // property reads, so hover never notified the app at all.
            onClicked: {
                if (entry.sendTriggered) entry.sendTriggered();
                else entry.triggered();
                root.dismissed();
            }
            onEntered: {
                if (entry.isSeparator) return;
                if (entry.sendOpened) entry.sendOpened();
                else entry.opened();
            }
            onExited: {
                if (entry.isSeparator) return;
                if (entry.sendClosed) entry.sendClosed();
                else entry.closed();
            }
        }
    }
}