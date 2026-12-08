import QtQuick
import Quickshell
import Quickshell.Wayland

/*
 * Launcher.qml
 *
 * Raycast-style launcher for the Quickshell session.
 *
 * The card is deliberately small and keyboard-first: type to filter desktop
 * entries, open windows, system commands and symbols, Up/Down to move, Enter
 * to activate, Esc to dismiss. A query that is a valid arithmetic expression
 * grows a calculator row at the top; Enter on that row copies the answer
 * instead of launching anything. Prefixes switch source: `f …`/`~/…` files,
 * `clip …` clipboard history, `g …`/`gh …`/`yt …` web search.
 *
 * One instance per screen, all bound to LauncherState. Trigger with
 * `qs ipc call launcher toggle` (SUPER+SPACE).
 */
PanelWindow {
    id: win

    required property var modelData

    readonly property int cardWidth: Math.max(320, Math.min(screen.width - 80, 640))
    readonly property int headerHeight: 58
    readonly property int footerHeight: 30
    readonly property int rows: Math.min(LauncherState.results.length,
                                         LauncherState.maxVisible)
    readonly property int listHeight: rows * LauncherState.rowHeight
    readonly property int cardHeight: win.headerHeight + 1
        + (win.rows > 0 ? win.listHeight + 8 : 64)
        + win.footerHeight

    screen: modelData
    // Fullscreen transparent surface so clicking outside the centered card
    // dismisses the launcher without dimming/blurring the rest of the screen.
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    // Keyboard focus while open so the search field receives keys.
    focusable: LauncherState.open
    visible: win.anim > 0.01

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"

    property bool opened: LauncherState.open
    property bool hadFocus: false
    property real anim: 0
    Behavior on anim { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    onOpenedChanged: {
        win.anim = win.opened ? 1 : 0;
        if (win.opened) {
            win.hadFocus = false;
            input.text = LauncherState.query;
            Qt.callLater(function() { input.forceActiveFocus(); });
        } else {
            win.hadFocus = false;
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: LauncherState.open
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: LauncherState.close()
    }

    Surface {
        id: card

        anchors.centerIn: parent
        width: win.cardWidth
        height: win.cardHeight
        radius: 18
        raised: false
        // Match bar pills (Surface default tintOpacity: 0.62) so Hyprland's
        // blur rule (quickshell-launcher) shows through cleanly behind the card.
        tintOpacity: 0.62
        borderWidth: 1
        borderAlpha: 0.85
        opacity: win.anim
        scale: 0.98 + win.anim * 0.02
        transformOrigin: Item.Center

        // Stop clicks inside the card from reaching the backdrop MouseArea.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Column {
            anchors.fill: parent
            spacing: 0

            // ── Search field ───────────────────────────────────
            Item {
                id: searchRow
                width: parent.width
                height: win.headerHeight

                MouseArea {
                    anchors.fill: parent
                    onClicked: input.forceActiveFocus()
                }

                Text {
                    id: searchGlyph
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰍉"
                    color: LauncherState.query !== "" ? Theme.accent : Theme.glassTextDim
                    font.family: Theme.fontMono
                    font.pixelSize: 19
                }

                TextInput {
                    id: input
                    anchors.left: searchGlyph.right
                    anchors.leftMargin: 12
                    anchors.right: closeButton.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    height: 30
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.glassText
                    font.family: Theme.fontUi
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g,
                                            Theme.accent.b, 0.35)
                    selectedTextColor: Theme.glassText
                    focus: LauncherState.open
                    clip: true

                    onActiveFocusChanged: {
                        if (activeFocus) win.hadFocus = true;
                        else if (win.hadFocus && LauncherState.open) LauncherState.close();
                    }
                    onTextChanged: {
                        if (text !== LauncherState.query) LauncherState.setQuery(text);
                    }
                    onAccepted: LauncherState.activate(LauncherState.selected)

                    Keys.onEscapePressed: function(event) {
                        LauncherState.close();
                        event.accepted = true;
                    }
                    Keys.onUpPressed: function(event) {
                        LauncherState.moveSelection(-1);
                        event.accepted = true;
                    }
                    Keys.onDownPressed: function(event) {
                        LauncherState.moveSelection(1);
                        event.accepted = true;
                    }
                }

                Rectangle {
                    id: closeButton
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    radius: 8
                    color: closeMouse.containsMouse ? Theme.glassRaised : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: Theme.glassTextDim
                        font.family: Theme.fontUi
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: LauncherState.close()
                    }
                }

                Text {
                    anchors.left: input.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search apps, windows, commands…"
                    visible: LauncherState.query === ""
                    color: Theme.glassTextDim
                    opacity: 0.72
                    font.family: Theme.fontUi
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.glassBorder.r, Theme.glassBorder.g,
                               Theme.glassBorder.b, 0.35)
            }

            // ── Results ────────────────────────────────────────
            Item {
                width: parent.width
                height: win.rows > 0 ? win.listHeight + 8 : 64

                ListView {
                    id: resultList
                    anchors.top: parent.top
                    anchors.topMargin: 4
                    width: parent.width
                    height: win.listHeight
                    visible: win.rows > 0
                    clip: true
                    model: LauncherState.results
                    currentIndex: LauncherState.selected
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: 0

                    delegate: Rectangle {
                        required property var modelData
                        required property int index

                        width: ListView.view ? ListView.view.width : 0
                        height: LauncherState.rowHeight
                        color: "transparent"

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            radius: 10
                            color: index === LauncherState.selected
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g,
                                          Theme.accent.b, 0.20)
                                : (rowMouse.containsMouse
                                    ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
                            Behavior on color { ColorAnimation { duration: 90 } }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 22
                            radius: 1.5
                            color: Theme.accent
                            visible: index === LauncherState.selected
                        }

                        Item {
                            id: iconBox
                            anchors.left: parent.left
                            anchors.leftMargin: 20
                            anchors.verticalCenter: parent.verticalCenter
                            width: 28
                            height: 28

                            Image {
                                id: rowIcon
                                anchors.fill: parent
                                visible: (modelData.icon || "") !== ""
                                source: {
                                    var ic = modelData.icon || "";
                                    if (ic === "") return "";
                                    if (ic.indexOf("image://") === 0 ||
                                        ic.indexOf("file://") === 0 ||
                                        ic.charAt(0) === "/") return ic;
                                    var fallback = modelData.kind === "window"
                                        ? "window" : "application-x-executable";
                                    return Quickshell.iconPath(ic, fallback);
                                }
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                sourceSize.width: 28
                                sourceSize.height: 28
                            }

                            Text {
                                // Not centred: Noto Color Emoji reports a huge
                                // advance width, so a centred emoji box pushed
                                // the glyph outside the 28px icon cell.
                                anchors.left: parent.left
                                anchors.leftMargin: modelData.kind === "emoji" ? 3 : 5
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !rowIcon.visible
                                text: {
                                    if (modelData.glyph) return modelData.glyph;
                                    switch (modelData.kind) {
                                    case "calc": return "󰃬";
                                    case "command": return "󰘳";
                                    case "window": return "󰖯";
                                    case "web": return "󰖟";
                                    case "file": return "󰈔";
                                    case "clipboard": return "󰅍";
                                    default: return "󰀻";
                                    }
                                }
                                color: (modelData.kind === "calc" || modelData.kind === "emoji")
                                    ? Theme.accent : Theme.glassTextDim
                                // The mono Nerd Font has no colour pictographs;
                                // emoji rows need the system emoji font.
                                font.family: modelData.kind === "emoji"
                                    ? "Noto Color Emoji" : Theme.fontMono
                                font.pixelSize: 18
                            }
                        }

                        Column {
                            anchors.left: iconBox.right
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.rightMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                text: modelData.title
                                color: modelData.kind === "calc"
                                    ? Theme.accent : Theme.glassText
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: modelData.subtitle || ""
                                visible: text !== ""
                                color: Theme.glassTextDim
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                LauncherState.selected = index;
                                LauncherState.activate(index);
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: win.rows === 0
                    text: "No matches"
                    color: Theme.glassTextDim
                    font.family: Theme.fontUi
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
            }

            // ── Footer hints ───────────────────────────────────
            Item {
                width: parent.width
                height: win.footerHeight

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        var item = LauncherState.results[LauncherState.selected];
                        if (!item) return "↑↓  navigate     ↵  open     esc  close";
                        switch (item.kind) {
                        case "calc": return "↑↓  navigate     ↵  copy result     esc  close";
                        case "emoji": return "↑↓  navigate     ↵  copy symbol     esc  close";
                        case "clipboard": return "↑↓  navigate     ↵  copy to clipboard     esc  close";
                        case "window": return "↑↓  navigate     ↵  focus window     esc  close";
                        case "command": return "↑↓  navigate     ↵  run command     esc  close";
                        case "calc-error": return "↑↓  navigate     esc  close";
                        case "message": return "esc  close";
                        default:
                            return item.focusAddress
                                ? "↑↓  navigate     ↵  focus     esc  close"
                                : "↑↓  navigate     ↵  open     esc  close";
                        }
                    }
                    color: Theme.glassTextDim
                    opacity: 0.8
                    font.family: Theme.fontUi
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: LauncherState.results.length
                        + (LauncherState.results.length === 1 ? " result" : " results")
                    color: Theme.glassTextDim
                    opacity: 0.65
                    font.family: Theme.fontUi
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Connections {
        target: LauncherState
        function onQueryChanged() {
            // The field is not bound to the singleton: a binding would fight
            // the TextInput's own text property while typing. Sync only when
            // the query is changed from outside (IPC, opening).
            if (input.text !== LauncherState.query)
                input.text = LauncherState.query;
        }
        function onSelectedChanged() {
            resultList.positionViewAtIndex(LauncherState.selected, ListView.Contain);
        }
    }
}
