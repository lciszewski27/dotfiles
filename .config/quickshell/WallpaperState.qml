pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

/*
 * WallpaperState.qml
 *
 * Wallpaper handling, done entirely by Quickshell (no awww): keeps the file
 * list for ~/Pictures/Wallpapers, publishes `current` for the background
 * layer, persists it to wallpaper.conf, and re-runs matugen with the same
 * flags as ~/.local/bin/theme-chnage.sh for the active GNOME color scheme,
 * followed by a config-only Hyprland reload for the new accent colour.
 */
Singleton {
    id: root

    property bool open: false
    property string current: ""
    property var wallpapers: []
    property bool applying: false

    readonly property string dir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    readonly property string confFile: Quickshell.env("HOME") + "/.config/quickshell/wallpaper.conf"

    function toggle() {
        root.open = !root.open;
        if (root.open) root.refresh();
    }

    function refresh() {
        lister.running = true;
    }

    function fullPath(name) {
        return root.dir + "/" + name;
    }

    function isCurrent(name) {
        return root.current !== "" && root.fullPath(name) === root.current;
    }

    function persistCurrent() {
        // Write-then-rename: a bare `>` truncate leaves an empty conf (and
        // no restored wallpaper) if the shell dies mid-write.
        saver.command = ["sh", "-c", "printf '%s' '" + root.current.replace(/'/g, "'\\''")
            + "' > '" + root.confFile + ".tmp' && mv '" + root.confFile + ".tmp' '"
            + root.confFile + "'"];
        saver.running = true;
    }

    function apply(path) {
        if (path === "" || root.applying) return;
        root.applying = true;
        applyWatchdog.restart();
        root.current = path;
        root.persistCurrent();
        schemeProbe.running = true;
    }

    // `applying` is cleared only by matugen's onExited; if schemeProbe or
    // matugen fails to *start* (missing binary) neither exited nor
    // streamFinished fires, and every later apply() would silently no-op.
    Timer {
        id: applyWatchdog
        interval: 60000
        onTriggered: root.applying = false
    }

    function applyName(name) {
        root.apply(root.fullPath(name));
    }

    function restore() {
        loader.running = true;
    }

    // Populate the list at shell start so the picker already knows its strip
    // width (and current index) on the very first open.
    Component.onCompleted: root.refresh()

    // After a light/dark switch, theme-chnage.sh has already applied the scheme
    // wallpaper with matugen. Mirror it into the panel background without a
    // second matugen run (the script owns theming) and persist it.
    function syncSchemeWallpaper() {
        schemeWallpaper.running = true;
    }

    Process {
        id: schemeWallpaper
        command: ["gsettings", "get", "org.gnome.desktop.interface", "color-scheme"]
        stdout: StdioCollector {
            onStreamFinished: {
                var dark = text.indexOf("dark") >= 0;
                var path = root.dir + "/" + (dark ? "night.png" : "day.png");
                // theme-chnage.sh already ran matugen for this wallpaper;
                // apply() would run it a second time (extra seconds of
                // churn, racy Theme.qml regeneration during QS reload).
                // Just mirror + persist here.
                if (path !== root.current) {
                    root.current = path;
                    root.persistCurrent();
                }
            }
        }
    }

    Process {
        id: lister
        command: ["ls", "-1", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = [];
                var lines = text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var f = lines[i].trim();
                    if (f !== "" && f.match(/\.(png|jpe?g|webp|gif|bmp)$/i)) out.push(f);
                }
                out.sort();
                root.wallpapers = out;
            }
        }
    }

    Process {
        id: loader
        command: ["cat", root.confFile]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim();
                if (p !== "") root.current = p;
            }
        }
    }

    Process {
        id: saver
    }

    // Same matugen invocation as theme-chnage.sh, following the active
    // GNOME color scheme (wallpaper change only — the scheme itself is
    // never flipped here).
    Process {
        id: schemeProbe
        command: ["gsettings", "get", "org.gnome.desktop.interface", "color-scheme"]
        stdout: StdioCollector {
            onStreamFinished: {
                var dark = text.indexOf("dark") >= 0;
                var mode = dark ? "dark" : "light";
                var prefer = dark ? "value" : "darkness";
                matugen.command = ["matugen", "image", root.current,
                    "-m", mode, "--type", "scheme-vibrant", "--prefer", prefer];
                matugen.running = true;
            }
        }
    }

    Process {
        id: matugen
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: {
            applyWatchdog.stop();
            root.applying = false;
            Quickshell.execDetached(["hyprctl", "reload", "config-only"]);
        }
    }
}
