import QtQuick
import Quickshell
import Quickshell.Io

/*
 * DiskModule.qml
 *
 * Root-filesystem usage pill, refreshed from `df` once a minute. Clicking
 * opens a terminal with the full `df -h` table (same pattern as the
 * updates module's click handler).
 */
Pill {
    id: root

    property string pctText: ""
    property string tooltipText: ""

    label: root.pctText
    tooltip: root.tooltipText
    keepVisible: false

    function parse(text) {
        var lines = String(text || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var fields = lines[i].trim().split(/\s+/);
            if (fields.length >= 5 && /^\d+%$/.test(fields[0])) {
                root.pctText = "󰋊 " + fields[0];
                root.tooltipText = "Root filesystem\nUsed " + fields[2]
                    + " of " + fields[1] + " (" + fields[0] + ")\nFree " + fields[3];
                return;
            }
        }
        root.pctText = "";
        root.tooltipText = "";
    }

    Process {
        id: reader
        command: ["df", "-h", "--output=pcent,size,used,avail,target", "/"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: reader.running = true
    }

    onClicked: Quickshell.execDetached(["kitty", "-e", "sh", "-c",
        "df -h; echo; echo Done - press Enter to close; read"])
}
