import QtQuick
import Quickshell
import "Ui.js" as Ui

/*
 * Port of modules/countdown/countdown.go. Target, icon, title and format
 * come from ShellPrefs (editable in the shell settings panel); the defaults
 * match the old waybar custom/countdown: 2027-05-04 09:00, Matura, {total-d}d.
 */
Pill {
    id: root

    property string targetText: ShellPrefs.countdownTarget
    property string targetLabel: ShellPrefs.countdownTitle
    property string formatString: ShellPrefs.countdownFormat
    property var target: null
    property var span: Ui.splitDuration(0)

    // No target (invalid date string): hide instead of showing a fake "0d"
    // (the tooltip still names the problem, and PrefsPanel shows the value).
    label: !root.target ? ""
        : (ShellPrefs.countdownIcon !== "" ? ShellPrefs.countdownIcon + "  " : "")
        + ((ShellPrefs.showCountdownTitle && root.targetLabel !== "")
            ? root.targetLabel + "  " : "")
        + Ui.applyFormat(Ui.resolveFormat(root.formatString), root.span)
    tooltip: root.target
        ? Ui.countdownTooltip(root.span, root.target, root.targetLabel)
        : "Countdown: invalid target"
    // Same default pill styling as the other modules; only an overdue
    // target keeps the red error state.
    stateClass: root.span.negative ? "overdue" : ""

    function recompute() {
        var now = new Date();
        var parsed = Ui.parseTarget(root.targetText, now);
        if (!parsed) {
            root.target = null;
            root.span = Ui.splitDuration(0);
            return;
        }
        root.target = parsed;
        root.span = Ui.splitDuration((parsed.getTime() - now.getTime()) / 1000);
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.recompute()
    }

    onClicked: root.recompute()
}
