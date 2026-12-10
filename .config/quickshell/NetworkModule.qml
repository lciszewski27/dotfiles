import QtQuick
import Quickshell
import Quickshell.Networking

/*
 * Port of waybar's network module. Left click opens the network dialog,
 * right click opens GNOME Wi-Fi settings, middle click opens nmtui.
 */
Pill {
    id: root

    property bool dialogOpen: false
    property var activeDevice: {
        var devices = Networking.devices.values;
        for (var i = 0; i < devices.length; i++) {
            if (devices[i].connected) return devices[i];
        }
        return null;
    }

    // Keep the speed sampler pinned to the active interface.
    onActiveDeviceChanged: NetSpeed.iface = root.activeDevice ? root.activeDevice.name : ""
    Component.onCompleted: NetSpeed.iface = root.activeDevice ? root.activeDevice.name : ""

    label: {
        if (!root.activeDevice) return "";
        if (root.activeDevice.type === DeviceType.Wifi) return "";
        return "";
    }

    stateClass: root.activeDevice ? "" : "active"

    tooltip: {
        var base;
        if (!root.activeDevice) {
            if (!Networking.wifiHardwareEnabled) base = "No Wi-Fi hardware";
            else if (!Networking.wifiEnabled) base = "Wi-Fi off — click for networks";
            else base = "Disconnected — click for networks";
        } else {
            // Only WiredDevice exposes `.network`. On Wi-Fi the SSID is the
            // connected entry in networks.values; without this the tooltip
            // showed the interface name ("wlan0") instead of the SSID.
            var net = root.activeDevice.network || null;
            if (!net && root.activeDevice.networks) {
                var nets = root.activeDevice.networks.values;
                for (var i = 0; i < nets.length; i++) {
                    if (nets[i].connected) { net = nets[i]; break; }
                }
            }
            var name2 = net ? net.name : root.activeDevice.name;
            var addr = root.activeDevice.address || "";
            base = addr !== "" ? (name2 || "network") + "\n" + addr : (name2 || "network");
        }
        return base + "\n↓ " + NetSpeed.downText + "  ↑ " + NetSpeed.upText;
    }

    emphasized: root.dialogOpen

    onClicked: function(event) {
        if (event.button === Qt.RightButton) {
            Quickshell.execDetached(["gnome-control-center", "wifi"]);
        } else if (event.button === Qt.MiddleButton) {
            Quickshell.execDetached(["ghostty", "-e", "nmtui"]);
        } else {
            root.dialogOpen = !root.dialogOpen;
        }
    }

    NetworkDialog {
        anchorItem: root
        show: root.dialogOpen
        onDismissed: root.dialogOpen = false
    }
}
