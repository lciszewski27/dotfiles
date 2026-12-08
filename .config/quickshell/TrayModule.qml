import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

/*
 * TrayModule.qml
 *
 * The bar's tray pill: a glass Surface wrapping the inline TrayRow, in its
 * original position at the start of the right-hand group.
 */
Surface {
    id: root

    // Drive visibility from the model directly. Binding it to `row.visible`
    // deadlocks on startup: the pill is hidden, Qt defers bindings inside the
    // invisible subtree, and the row never notices the first tray item.
    readonly property int count: SystemTray.items.values.length

    implicitWidth: count > 0 ? row.implicitWidth + 16 : 0
    implicitHeight: Theme.panelHeight
    visible: count > 0

    TrayRow {
        id: row
        anchors.centerIn: parent
        iconSpacing: ShellPrefs.traySpacing
    }
}
