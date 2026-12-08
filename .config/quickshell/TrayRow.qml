import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

/*
 * TrayRow.qml
 *
 * The status-notifier icons, drawn inline with no background of their own, so
 * the host (TrayModule) supplies the glass and padding. Left click activates,
 * middle click secondaryActivates, right click opens the app's DBusMenu
 * through TrayMenu.
 */
Item {
    id: root

    // The item whose context menu is open (null when closed). Owned here so
    // the host pill does not have to know about menus at all.
    property var menuItem: null
    property int iconSpacing: 9

    function openFirstMenu() {
        var items = SystemTray.items.values;
        for (var i = 0; i < items.length; i++) {
            if (items[i].hasMenu) {
                root.menuItem = items[i];
                console.log("OPENMENU item=" + items[i].id);
                return;
            }
        }
        console.log("OPENMENU no item");
    }

    readonly property int itemWidth: 14
    readonly property int count: SystemTray.items.values.length

    visible: count > 0
    implicitWidth: count > 0 ? count * itemWidth
        + (count - 1) * iconSpacing : 0
    implicitHeight: Theme.panelHeight

    Row {
        anchors.centerIn: parent
        spacing: root.iconSpacing

        Repeater {
            model: SystemTray.items
            delegate: Item {
                id: entry
                required property var modelData

                width: root.itemWidth
                height: Theme.panelHeight

                Image {
                    anchors.centerIn: parent
                    width: 13
                    height: 13
                    sourceSize.width: 13
                    sourceSize.height: 13
                    smooth: true

                    // Two-argument iconPath() asks Quickshell's icon provider
                    // for a fallback instead of painting a broken texture.
                    source: {
                        var icon = modelData.icon || "";
                        if (icon.indexOf("image://") === 0 || icon.indexOf("file://") === 0 ||
                            icon.charAt(0) === "/") return icon;
                        return Quickshell.iconPath(icon, "application-x-executable");
                    }
                }

                MouseArea {
                    id: trayMouse
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton && entry.modelData.hasMenu) {
                            root.menuItem = entry.modelData;
                        } else if (mouse.button === Qt.MiddleButton) {
                            entry.modelData.secondaryActivate();
                        } else {
                            entry.modelData.activate();
                        }
                    }
                }

                TooltipPopup {
                    anchorItem: entry
                    tipText: entry.modelData.tooltipTitle || entry.modelData.title || ""
                    show: trayMouse.containsMouse && root.menuItem === null
                }
            }
        }
    }

    TrayMenu {
        anchorItem: root
        item: root.menuItem
        onDismissed: root.menuItem = null
    }
}