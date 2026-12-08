import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Services.Notifications
import "Ui.js" as Ui

/*
 * Toast.qml
 *
 * One notification card. Extracted from shell.qml so the toast stack, the
 * notification centre and any future surface render the same card.
 *
 * `item` is a NotifyState entry: { n, id, ts, toastAlive, timeout }.
 *
 * Inline reply: apps that advertise `hasInlineReply` (most chat clients) get a
 * text field in the toast, so a message can be answered without opening the
 * app. The reply is sent through the notification's own D-Bus handle and the
 * card dismisses itself on success.
 */
Surface {
    id: root

    required property var item
    // `item` arrives with the Repeater delegate, so for the first frame n would
    // be undefined and every binding below would throw. A shared empty shell
    // keeps the bindings well-typed instead of sprinkling guards everywhere.
    readonly property var emptyNotification: ({
        urgency: NotificationUrgency.Normal, appName: "", appIcon: "", desktopEntry: "",
        summary: "", body: "", actions: [], hasInlineReply: false,
        inlineReplyPlaceholder: ""
    })
    property var n: root.item && root.item.n ? root.item.n : root.emptyNotification
    property bool critical: root.n.urgency === NotificationUrgency.Critical
    property bool showReply: false

    width: parent ? parent.width : 370
    radius: 16
    raised: false
    tintOpacity: 0.62
    borderWidth: root.critical ? 2 : 1
    borderColor: root.critical ? Theme.m3Error : Theme.glassBorder
    borderAlpha: root.critical ? 1 : 0.6

    implicitHeight: toastCol.implicitHeight + (root.showReply ? replyRow.implicitHeight + 8 : 0) + 26

    // Urgency accent stripe.
    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        width: 3
        radius: 2
        color: root.critical ? Theme.m3Error
            : root.n.urgency === NotificationUrgency.Low ? Theme.glassTextDim : Theme.accent
    }

    Column {
        id: toastCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 14
        anchors.rightMargin: 12
        anchors.topMargin: 10
        spacing: 4

        Row {
            width: parent.width
            spacing: 6

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                smooth: true
                source: {
                    if (!root.n) return "";
                    var ic = root.n.appIcon || root.n.desktopEntry || "";
                    if (ic.indexOf("image://") === 0 || ic.indexOf("file://") === 0 ||
                        ic.charAt(0) === "/") return ic;
                    return Quickshell.iconPath(ic || "dialog-information", "dialog-information");
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 18 - 24 - 12 - (tagLabel.visible ? 56 : 0)
                text: (root.n.appName || "notification") + " · "
                    + Qt.formatDateTime(new Date(root.item.ts), "HH:mm")
                color: Theme.glassTextDim
                font.family: Theme.fontUi
                font.pixelSize: 11
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                id: tagLabel
                anchors.verticalCenter: parent.verticalCenter
                width: 50
                text: root.n.urgency === NotificationUrgency.Critical ? "urgent"
                    : root.n.urgency === NotificationUrgency.Low ? "quiet" : ""
                visible: text !== ""
                color: root.critical ? Theme.m3Error : Theme.glassTextDim
                font.family: Theme.fontUi
                font.pixelSize: 10
                font.weight: Font.Bold
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 24
                text: "✕"
                color: toastXMouse.containsMouse ? Theme.accent : Theme.glassTextDim
                font.family: Theme.fontUi
                font.pixelSize: 13
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter

                MouseArea {
                    id: toastXMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotifyState.dismissNotification(root.item.id)
                }
            }
        }

        Text {
            width: parent.width
            text: root.n.summary || ""
            visible: text !== ""
            color: root.critical ? Theme.m3Error : Theme.glassText
            font.family: Theme.fontUi
            font.pixelSize: 13
            font.weight: Font.Bold
            wrapMode: Text.Wrap
        }

        Text {
            width: parent.width
            text: root.n.body || ""
            visible: text !== ""
            color: Theme.glassTextDim
            font.family: Theme.fontUi
            font.pixelSize: 12
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
            textFormat: Text.RichText
            maximumLineCount: 6
            elide: Text.ElideRight
        }

        Row {
            width: parent.width
            spacing: 6
            visible: root.n.actions.length > 0 || (root.n.hasInlineReply && root.n.inlineReplyPlaceholder !== "")

            Repeater {
                model: root.n.actions
                delegate: Rectangle {
                    required property var modelData
                    property var act: modelData

                    width: Math.min(actLabel.implicitWidth + 18, 160)
                    height: 26
                    radius: 7
                    color: actMouse.containsMouse ? Theme.accentSoft : Theme.glassRaised
                    border.color: Theme.glassBorder
                    border.width: 1

                    Text {
                        id: actLabel
                        anchors.centerIn: parent
                        width: parent.width - 18
                        text: act.text
                        color: Theme.glassText
                        font.family: Theme.fontUi
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                    }

                    MouseArea {
                        id: actMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            act.invoke();
                            NotifyState.dismissNotification(root.item.id);
                        }
                    }
                }
            }

            // "Reply" uncovers the inline text field instead of sending an
            // empty message, which some clients interpret as a dismissal.
            Rectangle {
                visible: root.n.hasInlineReply && root.n.inlineReplyPlaceholder !== "" && !root.showReply
                width: Math.min(replyLabel.implicitWidth + 18, 160)
                height: 26
                radius: 7
                color: replyMouse.containsMouse ? Theme.accentSoft : Theme.glassRaised
                border.color: Theme.glassBorder
                border.width: 1

                Text {
                    id: replyLabel
                    anchors.centerIn: parent
                    text: "󰍬  Reply"
                    color: Theme.glassText
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }

                MouseArea {
                    id: replyMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.showReply = true;
                        replyField.forceActiveFocus();
                    }
                }
            }
        }
    }

    // ── Inline reply field ────────────────────────────────────
    Row {
        id: replyRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: toastCol.bottom
        anchors.topMargin: 8
        anchors.leftMargin: 14
        anchors.rightMargin: 12
        spacing: 6
        visible: root.showReply

        Controls.TextField {
            id: replyField
            width: parent.width - sendBtn.width - 6
            height: 26
            placeholderText: root.n.inlineReplyPlaceholder || "Reply…"
            color: Theme.glassText
            placeholderTextColor: Theme.glassTextDim
            background: Rectangle {
                radius: 7
                color: Theme.glass
                border.color: Theme.glassBorder
                border.width: 1
            }
            onAccepted: root.send()
            Keys.onEscapePressed: root.showReply = false
        }

        Rectangle {
            id: sendBtn
            width: 32
            height: 26
            radius: 7
            color: sendMouse.containsMouse ? Theme.accent : Theme.glassRaised
            border.color: Theme.glassBorder
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "➤"
                color: sendMouse.containsMouse ? Theme.glass : Theme.glassText
                font.pixelSize: 12
            }

            MouseArea {
                id: sendMouse
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.send()
            }
        }
    }

    function send() {
        var txt = replyField.text.trim();
        if (txt === "") return;
        root.n.sendInlineReply(txt);
        NotifyState.dismissNotification(root.item.id);
    }

    // Whole-card dismissal, except while selecting the reply field.
    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: NotifyState.dismissNotification(root.item.id)
    }

    // Time-to-live progress (critical/sticky ones persist).
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.bottomMargin: 8
        height: 2
        radius: 1
        color: Theme.glassBorder
        visible: root.item.timeout > 0

        Rectangle {
            id: toastProgress
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: parent.height
            radius: 1
            color: root.critical ? Theme.m3Error : Theme.accent
        }

        NumberAnimation {
            target: toastProgress
            property: "width"
            from: 346 - 28
            to: 0
            duration: root.item.timeout
            running: root.item.timeout > 0
            onFinished: NotifyState.dismissToast(root.item.id)
        }
    }

    Timer {
        interval: root.item.timeout > 0 ? root.item.timeout + 500 : 0
        running: root.item.timeout > 0
        onTriggered: NotifyState.dismissToast(root.item.id)
    }

    }