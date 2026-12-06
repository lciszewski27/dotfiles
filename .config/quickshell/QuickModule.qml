import QtQuick
import Quickshell

/*
 * QuickModule.qml
 *
 * The bar's control-centre button: the CachyOS mark (Theme.glyphCachy, the
 * distro's Nerd Font glyph) as the pill's icon. One element, not two — the
 * logo *is* the control-centre icon.
 *
 * Left click opens Quick Settings, right click locks, middle click opens the
 * audio mixer.
 */
Pill {
    id: root

    label: ""
    icon: Theme.glyphCachy
    tooltip: "Control centre" + (NotifyState.unread > 0 ? " · " + NotifyState.unread + " unread" : "")
    emphasized: QuickState.open
    stateClass: QuickState.open ? "active" : ""

    onClicked: function(event) {
        if (event.button === Qt.RightButton) {
            LockState.lock();
        } else if (event.button === Qt.MiddleButton) {
            Quickshell.execDetached(["pavucontrol", "-t", "4"]);
        } else {
            QuickState.toggle();
        }
    }
}