pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "Ui.js" as Ui

/*
 * LauncherState.qml
 *
 * Shared state for the Raycast-style launcher: whether it is open, the query,
 * the filtered result list and the keyboard cursor.
 *
 * Results are a plain JS array of small objects so the view can render every
 * row kind from one model:
 *
 *   { kind: "calc",      title: "= 2", ... }                       copy answer
 *   { kind: "app",       title: "Firefox", entry: ... }           launch/focus
 *   { kind: "window",    title: "…", address: "0x…" }              focus window
 *   { kind: "command",   title: "Lock screen", action: "lock" }   run command
 *   { kind: "web",       title: "GitHub: …", url: "https://…" }    open browser
 *   { kind: "file",      title: "report.md", path: "/home/…" }    open file
 *   { kind: "clipboard", title: "first line", valueText: "…" }    copy again
 *   { kind: "emoji",     title: "Rocket", glyph: "🚀", … }         copy glyph
 *
 * Application rows keep a reference to the DesktopEntry so activating one is
 * entry.execute() (or a focus dispatch when that app is already open). The
 * calculator never executes input, it only evaluates the grammar in
 * Ui.evaluateExpression().
 *
 * Modes (see Ui.parseLauncherMode):
 *   `f <term>` or `~/<term>`  search files under $HOME with fd
 *   `clip …` / `clipboard …`  search the clipboard history
 *   `g …`, `gh …`, `yt …` …   search Google/GitHub/YouTube/… (Ui providers)
 * Plain text searches apps, open windows, system commands and symbols, and
 * falls back to a web-search row when nothing else matches.
 *
 * With an empty query the app list is ordered by launch frecency (persisted
 * in ~/.local/state/quickshell/launcher/launch-stats.json): most launches
 * first, then most recent, then name. Apps never launched from here keep
 * alphabetical order at the bottom.
 */
Singleton {
    id: root

    property bool open: false
    property string query: ""
    property var results: []
    property int selected: 0

    // Keep the card a sensible height on every screen; the ListView scrolls
    // beyond this many rows. Adjustable in the shell settings panel.
    readonly property int maxVisible: ShellPrefs.launcherRows
    readonly property int rowHeight: 48

    readonly property string clipboardFile: Quickshell.env("HOME")
        + "/.local/state/quickshell/launcher/clipboard-history.jsonl"
    readonly property string clipboardScript: Quickshell.env("HOME")
        + "/.config/quickshell/clipboard-history.py"
    property var clipboardEntries: []

    // Frecency: how often each app was launched from here, persisted as
    // { "<entry.id>": { count, last } } (epoch ms). With an empty query the
    // app list is sorted by it (most launches first, then most recent);
    // with a query it only breaks ties / adds a small capped bonus, so a
    // frequent app never outranks a much better textual match.
    readonly property string launchStatsFile: Quickshell.env("HOME")
        + "/.local/state/quickshell/launcher/launch-stats.json"
    property var launchStats: ({})
    property bool launchStatsReady: false
    property bool launchStatsDirty: false

    property var fileRows: []
    property string fileForQuery: ""
    property string filePendingQuery: ""
    property var filePendingMode: null

    function toggle() {
        if (root.open) root.close();
        else root.show();
    }

    function show() {
        root.query = "";
        root.selected = 0;
        root.loadClipboard();
        root.refresh();
        root.open = true;
    }

    function close() {
        root.open = false;
    }

    function setQuery(text) {
        if (root.query === text) return;
        root.query = text;
        root.selected = 0;
        root.refresh();
    }

    function moveSelection(delta) {
        if (root.results.length === 0) return;
        var next = root.selected + delta;
        if (next < 0) next = root.results.length - 1;
        if (next >= root.results.length) next = 0;
        root.selected = next;
    }

    function activate(index) {
        var item = root.results[index];
        if (!item) return;

        if (item.kind === "calc" || item.kind === "emoji" || item.kind === "clipboard") {
            // The answer/entry is already on screen; Enter puts it back on
            // the clipboard (the watcher de-duplicates the re-copy).
            Quickshell.execDetached(["wl-copy", item.valueText || ""]);
            root.close();
        } else if (item.kind === "app") {
            root.recordLaunch(item.entryId
                || (item.entry ? item.entry.id : "") || "");
            root.close();
            if (item.focusAddress) {
                root.focusWindow(item.focusAddress);
                return;
            }
            try {
                item.entry.execute();
            } catch (e) {
                // A broken desktop entry should not take the launcher down.
                console.warn("launcher: failed to execute", item.title, e);
            }
        } else if (item.kind === "window") {
            root.close();
            root.focusWindow(item.address);
        } else if (item.kind === "command") {
            root.runCommand(item);
        } else if (item.kind === "web") {
            root.close();
            Quickshell.execDetached(["xdg-open", item.url]);
        } else if (item.kind === "file") {
            root.close();
            Quickshell.execDetached(["xdg-open", item.path]);
        }
        // calc-error / message rows stay open so the query can be fixed.
    }

    function focusWindow(address) {
        if (!address) return;
        // Same Lua-dispatcher split as Overview.qml.
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + address + "\" })");
        } else {
            Hyprland.dispatch("focuswindow address:" + address);
        }
    }

    function runCommand(item) {
        var action = item.action || "";
        root.close();
        if (action === "lock") LockState.lock();
        else if (action === "suspend") PowerState.run("sleep");
        else if (action === "reboot") PowerState.run("reboot");
        else if (action === "shutdown") PowerState.run("shutdown");
        else if (action === "logout") PowerState.run("logout");
        else if (action === "quick-settings") QuickState.toggle();
        else if (action === "prefs") ShellPrefs.togglePanel();
        else if (action === "wallpaper") WallpaperState.toggle();
        else if (action === "overview") OverviewState.toggle();
        else if (action === "night-light") NightLightState.toggle();
        else if (action === "appearance") NightLightState.toggleScheme();
        else if (action === "dnd") NotifyState.dnd = !NotifyState.dnd;
        else if (action === "terminal") Quickshell.execDetached(["kitty"]);
        else if (action === "copy-datetime" || action === "copy-date") {
            Quickshell.execDetached(["wl-copy", item.valueText || ""]);
        }
        else if (action === "media-playpause") MediaState.togglePlaying();
        else if (action === "media-next") MediaState.next();
        else if (action === "media-previous") MediaState.previous();
    }

    function refresh() {
        var out = [];
        var q = root.query.trim();
        var mode = Ui.parseLauncherMode(q);

        if (mode.mode === "file") {
            if (mode.term === "") {
                // `f ` with nothing after it: runFileSearch() would return
                // without applying rows and leave "Searching…" up forever.
                out.push({ kind: "message", title: "Type to search files",
                           subtitle: "Searches $HOME with fd", icon: "folder" });
            } else if (root.fileForQuery === q) {
                out = root.fileRows.slice(0);
                if (out.length === 0) {
                    out.push({ kind: "message", title: "No files found",
                               subtitle: mode.term, icon: "folder" });
                }
            } else {
                out.push({ kind: "message", title: "Searching files…",
                           subtitle: mode.term, icon: "folder" });
                root.queueFileSearch(q, mode);
            }
        } else if (mode.mode === "clipboard") {
            out = root.clipboardResults(mode.term);
        } else {
            var hasCalc = false;
            var calc = Ui.evaluateExpression(q);
            if (calc) {
                hasCalc = true;
                if (calc.ok) {
                    out.push({
                        kind: "calc",
                        title: "= " + calc.text,
                        subtitle: calc.expression + "   ·   Enter copies the result",
                        icon: "accessories-calculator",
                        valueText: calc.text,
                        expression: calc.expression
                    });
                } else {
                    out.push({
                        kind: "calc-error",
                        title: calc.error || "Invalid expression",
                        subtitle: "Try 2*(3+4), sqrt(81) or 15%",
                        icon: "dialog-error"
                    });
                }
            }

            var web = Ui.parseLauncherWebQuery(q);
            if (web) {
                out.push({
                    kind: "web",
                    title: web.label + ": " + web.term,
                    subtitle: "Search the web · Enter opens your browser",
                    icon: "internet-web-browser",
                    url: web.url
                });
            }

            var scored = [];
            var windows = q !== "" ? (Hyprland.toplevels.values || []) : [];
            var running = root.runningWindowMap(windows);

            var entries = DesktopEntries.applications.values || [];
            var seen = {};
            for (var i = 0; i < entries.length; i++) {
                var entry = entries[i];
                if (!entry || entry.noDisplay) continue;
                if (seen[entry.id]) continue;
                seen[entry.id] = true;

                var score = root.scoreEntry(entry, q);
                if (score < 0) continue;

                var baseSubtitle = entry.genericName || entry.comment || entry.id || "";
                var focusAddress = q !== "" ? root.focusAddressForEntry(entry, running) : "";
                var subtitle = focusAddress
                    ? (baseSubtitle !== "" ? baseSubtitle + " · already open" : "Already open")
                    : baseSubtitle;
                var stats = root.launchStats[entry.id] || null;
                scored.push({
                    score: score,
                    order: 0,
                    launches: stats ? (stats.count || 0) : 0,
                    last: stats ? (stats.last || 0) : 0,
                    item: {
                        kind: "app",
                        title: entry.name || entry.id || "Application",
                        subtitle: subtitle,
                        icon: entry.icon || "",
                        entry: entry,
                        entryId: entry.id || "",
                        focusAddress: focusAddress
                    }
                });
            }

            if (q !== "") {
                for (var w = 0; w < windows.length; w++) {
                    var tl = windows[w];
                    if (!tl || !tl.address) continue;
                    var winClass = root.windowClassOf(tl);
                    var winTitle = tl.title || winClass || "Window";
                    var ws = root.windowWorkspace(tl);
                    var winScore = Ui.scoreLauncherText(
                        winTitle, winClass + " " + tl.title + " window workspace " + ws, q);
                    if (winScore < 0) continue;
                    scored.push({
                        score: winScore + 25,
                        order: 1,
                        item: {
                            kind: "window",
                            title: winTitle,
                            subtitle: (winClass ? winClass.split(".").pop() : "Window")
                                + (ws !== "" ? " · workspace " + ws : "")
                                + (tl.activated ? " · focused" : ""),
                            icon: winClass,
                            address: tl.address
                        }
                    });
                }

                root.appendCommands(scored, q);

                var symbols = Ui.launcherEmojiMatches(q);
                for (var s = 0; s < symbols.length; s++) {
                    scored.push({
                        score: symbols[s].score,
                        order: 3,
                        item: {
                            kind: "emoji",
                            title: symbols[s].name,
                            subtitle: symbols[s].keywords,
                            icon: "",
                            glyph: symbols[s].glyph,
                            valueText: symbols[s].valueText
                        }
                    });
                }

                var domainUrl = Ui.launcherDomainUrl(q);
                if (domainUrl !== "") {
                    scored.push({
                        score: 1200,
                        order: 0,
                        item: {
                            kind: "web",
                            title: "Open " + q,
                            subtitle: domainUrl,
                            icon: "internet-web-browser",
                            url: domainUrl
                        }
                    });
                }
            }

            scored.sort(function(a, b) {
                if (b.score !== a.score) return b.score - a.score;
                if (a.order !== b.order) return a.order - b.order;
                // Frecency tie-break: most launches, then most recent. With
                // an empty query every app scores 1, so this is what puts
                // the most frequently launched apps first on open.
                if ((b.launches || 0) !== (a.launches || 0))
                    return (b.launches || 0) - (a.launches || 0);
                if ((b.last || 0) !== (a.last || 0))
                    return (b.last || 0) - (a.last || 0);
                var an = (a.item.title || "").toLowerCase();
                var bn = (b.item.title || "").toLowerCase();
                return an < bn ? -1 : (an > bn ? 1 : 0);
            });
            for (var k = 0; k < scored.length; k++) out.push(scored[k].item);

            if (q !== "" && !web && !hasCalc && scored.length === 0) {
                out.push({
                    kind: "web",
                    title: "Search Google for \"" + q + "\"",
                    subtitle: "No matches · Enter searches the web",
                    icon: "internet-web-browser",
                    url: Ui.launcherWebSearchUrl(q)
                });
            }
        }

        root.results = out;
        if (root.selected >= out.length) root.selected = Math.max(0, out.length - 1);
        if (root.selected < 0) root.selected = 0;
    }

    // Higher is better; -1 means the entry does not match every token.
    function scoreEntry(entry, q) {
        var name = (entry.name || "").toLowerCase();
        if (q === "") return 1;

        var query = q.toLowerCase();
        var fields = [
            name,
            (entry.genericName || "").toLowerCase(),
            (entry.comment || "").toLowerCase(),
            (entry.id || "").toLowerCase(),
            (entry.startupClass || "").toLowerCase()
        ];

        var keywords = entry.keywords || [];
        for (var k = 0; k < keywords.length; k++) {
            fields.push(String(keywords[k]).toLowerCase());
        }

        var all = fields.join(" ");
        var tokens = query.split(/\s+/);
        for (var t = 0; t < tokens.length; t++) {
            if (tokens[t] !== "" && all.indexOf(tokens[t]) < 0) return -1;
        }

        var score;
        if (name === query) score = 1000;
        else if (name.indexOf(query) === 0) score = 800;
        else if (name.indexOf(query) > 0) score = 600 - Math.min(100, name.indexOf(query));
        else if (all.indexOf(query) >= 0) score = 400;
        else score = 200;

        // Prefer shorter names when two entries match equally well, with a
        // small frecency bonus (capped well below the gaps between match
        // tiers: exact 1000 / prefix 800 / substring 600-) so frequency
        // orders near-equal matches without beating a clearly better one.
        var stats = root.launchStats[entry.id] || null;
        var bonus = stats ? Math.min(100, (stats.count || 0) * 5) : 0;
        return score - Math.min(50, name.length) + bonus;
    }

    /* ── Launch frecency ──────────────────────────────────────── */

    function recordLaunch(entryId) {
        if (!entryId) return;
        var prev = root.launchStats[entryId] || null;
        var next = {};
        for (var k in root.launchStats) next[k] = root.launchStats[k];
        next[entryId] = {
            count: (prev ? (prev.count || 0) : 0) + 1,
            last: Date.now()
        };
        root.launchStats = next;
        root.launchStatsDirty = true;
        statsSaveTimer.restart();
    }

    Timer {
        id: statsSaveTimer
        interval: 250
        onTriggered: root.writeLaunchStats()
    }

    Process {
        id: statsSaver
    }

    function writeLaunchStats() {
        if (!root.launchStatsDirty) return;
        // Changing the command of a running Process is a no-op in
        // Quickshell; retry once it has finished instead of losing the save.
        if (statsSaver.running) {
            statsSaveTimer.restart();
            return;
        }
        root.launchStatsDirty = false;

        var data = root.launchStats;
        var keys = Object.keys(data);
        if (keys.length > 500) {
            // Keep the file bounded: the 500 most recently launched apps.
            keys.sort(function(a, b) {
                return ((data[b] || {}).last || 0) - ((data[a] || {}).last || 0);
            });
            var capped = {};
            for (var i = 0; i < 500; i++) capped[keys[i]] = data[keys[i]];
            data = capped;
            root.launchStats = capped;
        }

        var dir = root.launchStatsFile.slice(0,
            root.launchStatsFile.lastIndexOf("/"));
        statsSaver.command = ["sh", "-c",
            "mkdir -p '" + dir + "' && printf '%s' '"
            + JSON.stringify(data).replace(/'/g, "'\\''")
            + "' > '" + root.launchStatsFile + ".tmp' && mv '"
            + root.launchStatsFile + ".tmp' '" + root.launchStatsFile + "'"];
        statsSaver.running = true;
    }

    Process {
        id: statsLoader
        command: ["cat", root.launchStatsFile]
        stdout: StdioCollector {
            onStreamFinished: root.parseLaunchStats(text)
        }
    }

    function loadLaunchStats() {
        statsLoader.running = true;
    }

    function parseLaunchStats(text) {
        var raw = String(text || "").trim();
        if (raw !== "") {
            try {
                var data = JSON.parse(raw);
                if (data && typeof data === "object") {
                    // Merge under anything already recorded this session, so
                    // a launch raced ahead of the load is not overwritten.
                    var merged = {};
                    for (var k in data) merged[k] = data[k];
                    for (var cur in root.launchStats)
                        merged[cur] = root.launchStats[cur];
                    root.launchStats = merged;
                }
            } catch (e) {
                console.warn("launcher: ignoring invalid launch-stats.json", e);
            }
        }
        root.launchStatsReady = true;
        if (root.open && root.query.trim() === "") root.refresh();
    }

    /* ── Open windows ─────────────────────────────────────────── */

    function windowClassOf(tl) {
        if (!tl) return "";
        var ipc = tl.lastIpcObject || null;
        if (ipc && ipc.class) return String(ipc.class);
        if (ipc && ipc.initialClass) return String(ipc.initialClass);
        if (tl.wayland && tl.wayland.appId) return String(tl.wayland.appId);
        return "";
    }

    function windowWorkspace(tl) {
        if (!tl) return "";
        var ws = tl.workspace || null;
        if (ws) {
            if (ws.name) return String(ws.name);
            if (ws.id !== undefined && ws.id !== null) return String(ws.id);
        }
        var ipc = tl.lastIpcObject || null;
        if (ipc && ipc.workspace) {
            var w = ipc.workspace;
            if (typeof w === "object") {
                if (w.name) return String(w.name);
                if (w.id !== undefined && w.id !== null) return String(w.id);
            } else {
                return String(w);
            }
        }
        return "";
    }

    function addRunningWindow(map, key, address) {
        if (!key || !address) return;
        var lower = String(key).toLowerCase();
        if (!map[lower]) map[lower] = address;
        var last = lower.split(".").pop();
        if (last && !map[last]) map[last] = address;
    }

    function runningWindowMap(windows) {
        var map = {};
        for (var i = 0; i < windows.length; i++) {
            var tl = windows[i];
            if (!tl || !tl.address) continue;
            root.addRunningWindow(map, root.windowClassOf(tl), tl.address);
            var ipc = tl.lastIpcObject || null;
            if (ipc) root.addRunningWindow(map, ipc.initialClass || "", tl.address);
            if (tl.wayland) root.addRunningWindow(map, tl.wayland.appId || "", tl.address);
        }
        return map;
    }

    function focusAddressForEntry(entry, map) {
        var bareId = (entry.id || "").replace(/\.desktop$/i, "");
        var keys = [entry.startupClass || "", bareId, entry.id || ""];
        for (var i = 0; i < keys.length; i++) {
            var key = String(keys[i]).toLowerCase();
            if (!key) continue;
            if (map[key]) return map[key];
            var last = key.split(".").pop();
            if (last && map[last]) return map[last];
        }
        return "";
    }

    /* ── System / session commands ────────────────────────────── */

    function appendCommands(scored, q) {
        function add(title, subtitle, icon, aliases, action, valueText) {
            var score = Ui.scoreLauncherText(title, aliases, q);
            if (score < 0) return;
            scored.push({
                score: score,
                order: 2,
                item: {
                    kind: "command",
                    title: title,
                    subtitle: subtitle,
                    icon: icon,
                    action: action,
                    valueText: valueText || ""
                }
            });
        }

        add("Lock screen", "System · lock the session", "system-lock-screen",
            "lock screen lock session password secure", "lock");
        add("Suspend", "System · lock first, then suspend", "system-suspend",
            "suspend sleep power", "suspend");
        add("Restart", "System · reboot the machine", "system-reboot",
            "restart reboot power", "reboot");
        add("Shut down", "System · power off", "system-shutdown",
            "shutdown shut down power off halt", "shutdown");
        add("Log out", "System · end this session", "system-log-out",
            "log out logout exit session quit", "logout");
        add("Quick Settings", "Quickshell · control centre panel", "preferences-system",
            "quick settings control centre panel toggles", "quick-settings");
        add("Settings", "Quickshell · shell settings and bar widgets", "preferences-system",
            "settings preferences shell settings quickshell settings panel widgets", "prefs");
        add("Wallpaper Picker", "Quickshell · change wallpaper", "preferences-desktop-wallpaper",
            "wallpaper picker background picture image", "wallpaper");
        add("Window Overview", "Quickshell · show all windows", "preferences-system-windows",
            "window overview windows expo all windows show", "overview");
        if (NightLightState.available) {
            add("Night Light",
                NightLightState.enabled
                    ? "Quickshell · on · " + Math.round(NightLightState.temperature) + "K"
                    : "Quickshell · off",
                "night-light", "night light hyprsunset temperature warm", "night-light");
        }
        add("Appearance", NightLightState.darkMode ? "Quickshell · switch to light" : "Quickshell · switch to dark",
            "dark-mode", "appearance dark mode light mode theme scheme", "appearance");
        add("Do Not Disturb",
            NotifyState.dnd ? "Quickshell · notifications held" : "Quickshell · notifications on",
            "notification", "do not disturb dnd notifications mute silent", "dnd");
        add("Terminal", "Kitty", "kitty", "terminal kitty shell console prompt", "terminal");

        var player = MediaState.activePlayer();
        if (player) {
            var track = (player.trackTitle || "Unknown title")
                + (player.trackArtist ? " · " + player.trackArtist : "");
            add(player.isPlaying ? "Pause" : "Play", track, "media-player",
                "play pause media player " + track, "media-playpause");
            add("Next Track", track, "media-skip-forward",
                "next track media player skip", "media-next");
            add("Previous Track", track, "media-skip-backward",
                "previous track media player back", "media-previous");
        }

        var now = new Date();
        add("Copy Date and Time", Qt.formatDateTime(now, "yyyy-MM-dd HH:mm:ss"),
            "x-office-calendar", "copy date time now timestamp clipboard", "copy-datetime",
            Qt.formatDateTime(now, "yyyy-MM-dd HH:mm:ss"));
        add("Copy Date", Qt.formatDateTime(now, "yyyy-MM-dd"),
            "x-office-calendar", "copy date today clipboard", "copy-date",
            Qt.formatDateTime(now, "yyyy-MM-dd"));
    }

    /* ── Clipboard history ────────────────────────────────────── */

    // wl-paste --watch runs the helper for every new selection; the helper
    // de-duplicates and caps the JSONL history. Sensitive copies never reach
    // disk (CLIPBOARD_STATE != "data" is dropped by the helper).
    Process {
        id: clipboardWatcher
        command: ["wl-paste", "-w", "python3", root.clipboardScript, root.clipboardFile]
        running: true
    }

    Process {
        id: clipboardLoader
        command: ["cat", root.clipboardFile]
        stdout: StdioCollector {
            onStreamFinished: root.parseClipboardHistory(text)
        }
    }

    function loadClipboard() {
        clipboardLoader.running = true;
    }

    function parseClipboardHistory(text) {
        var entries = [];
        var lines = String(text || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            if (line === "") continue;
            try {
                var entry = JSON.parse(line);
                if (entry && typeof entry.text === "string") entries.push(entry);
            } catch (e) {
                // A partially written last line (concurrent copy) is dropped.
            }
        }
        root.clipboardEntries = entries;
        if (root.open && Ui.parseLauncherMode(root.query).mode === "clipboard") root.refresh();
    }

    function clipboardResults(term) {
        var out = [];
        var needle = String(term || "").toLowerCase();
        var tokens = needle === "" ? [] : needle.split(/\s+/);
        for (var i = 0; i < root.clipboardEntries.length && out.length < 24; i++) {
            var text = String(root.clipboardEntries[i].text || "");
            if (text === "") continue;
            var lower = text.toLowerCase();
            var matches = true;
            for (var t = 0; t < tokens.length; t++) {
                if (tokens[t] !== "" && lower.indexOf(tokens[t]) < 0) { matches = false; break; }
            }
            if (!matches) continue;
            var parts = text.split("\n");
            var first = parts[0].trim() || "(blank first line)";
            var title = first.length > 72 ? first.slice(0, 72) + "…" : first;
            var rest = parts.length > 1 ? parts.slice(1).join(" ").trim() : "";
            var subtitle = rest !== ""
                ? "Clipboard · " + (rest.length > 90 ? rest.slice(0, 90) + "…" : rest)
                : "Clipboard · " + text.length + " chars";
            out.push({
                kind: "clipboard",
                title: title,
                subtitle: subtitle,
                icon: "edit-paste",
                valueText: text
            });
        }
        if (out.length === 0) {
            var hasEntries = root.clipboardEntries.length > 0;
            out.push({
                kind: "message",
                title: hasEntries ? "No matching clipboard entries" : "No clipboard history yet",
                subtitle: hasEntries ? term : "Copy some text first — history is stored locally",
                icon: "edit-paste"
            });
        }
        return out;
    }

    /* ── File search (fd, debounced) ──────────────────────────── */

    Timer {
        id: fileDebounce
        interval: 140
        onTriggered: root.runFileSearch()
    }

    Process {
        id: fileFinder
        stdout: StdioCollector {
            onStreamFinished: root.applyFileSearch(text)
        }
    }

    function queueFileSearch(q, mode) {
        root.filePendingQuery = q;
        root.filePendingMode = mode;
        fileDebounce.restart();
    }

    function runFileSearch() {
        if (root.query !== root.filePendingQuery || !root.filePendingMode) return;
        var mode = root.filePendingMode;
        if (!mode.term) return;
        root.fileForQuery = root.filePendingQuery;
        if (fileFinder.running) fileFinder.running = false;
        fileFinder.command = [
            "fd", "--fixed-strings", "--max-results", "24",
            "--hidden", "--exclude", ".git", "--exclude", "node_modules",
            "--exclude", ".cache",
            "--type", "f", "--type", "d",
            mode.term, Quickshell.env("HOME")
        ];
        fileFinder.running = true;
    }

    function applyFileSearch(text) {
        // Ignore output for a query the user has already moved past.
        if (root.fileForQuery !== root.query) return;
        var out = [];
        var lines = String(text || "").split("\n");
        for (var i = 0; i < lines.length && out.length < 24; i++) {
            var path = lines[i].trim();
            if (path === "") continue;
            var base = path.split("/").pop() || path;
            out.push({
                kind: "file",
                title: base,
                subtitle: path,
                icon: Ui.launcherFileIcon(path),
                path: path
            });
        }
        root.fileRows = out;
        root.refresh();
    }

    Component.onCompleted: {
        root.refresh();
        root.loadClipboard();
        root.loadLaunchStats();
    }

    // DesktopEntries scans asynchronously; refresh when the model arrives.
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { root.refresh(); }
    }
}
