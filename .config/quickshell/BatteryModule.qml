import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "Ui.js" as Ui

/*
 * BatteryModule.qml
 *
 * UPower display-device pill: icon by charge level (Ui.batteryIcon) plus
 * percentage. Hidden when no battery is present (desktops without UPower
 * battery devices simply never show it); low charge while discharging
 * switches to the error colour.
 */
Pill {
    id: root

    property var dev: UPower.displayDevice
    readonly property bool present: dev && dev.isPresent && dev.percentage > 0
    readonly property bool charging: dev
        && (dev.state === UPowerDeviceState.Charging
            || dev.state === UPowerDeviceState.FullyCharged)
    readonly property int pct: dev ? Math.round(dev.percentage) : 0

    label: root.present ? Ui.batteryIcon(root.pct, root.charging) + " " + root.pct + "%" : ""
    tooltip: root.present
        ? root.pct + "% · " + UPowerDeviceState.toString(dev.state)
            + (dev.state === UPowerDeviceState.Discharging && dev.timeToEmpty > 0
                ? "\n" + Ui.humanDuration(dev.timeToEmpty) + " left" : "")
            + (root.charging && dev.timeToFull > 0
                ? "\nfull in " + Ui.humanDuration(dev.timeToFull) : "")
        : ""
    stateClass: root.present && root.pct <= 20
        && dev.state === UPowerDeviceState.Discharging ? "error" : ""
    keepVisible: false

    onClicked: Quickshell.execDetached(["gnome-control-center", "power"])
}
