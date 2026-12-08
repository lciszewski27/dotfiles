local mainMod = "SUPER"

-- Example binds, see https://wiki.hypr.land/Configuring/Basics/Binds/ for more
hl.bind(mainMod .. " + return", hl.dsp.exec_cmd("kitty"))
-- SUPER+SPACE is the Quickshell launcher (apps + inline calculator). Vicinae
-- is still installed, but no longer owns this key or autostarts.
hl.bind(mainMod .. " + space", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
-- Quickshell owns session lock (WlSessionLock + PAM) and power menu:
-- SUPER+L locks, SUPER+Q opens the quickshell power overlay.
hl.bind(mainMod .. " + l", hl.dsp.exec_cmd("qs ipc call lock lock"))
hl.bind(mainMod .. " + q", hl.dsp.exec_cmd("qs ipc call power toggle"))
hl.bind(mainMod .. " + w", hl.dsp.exec_cmd("qs ipc call wallpaper toggle"))
-- Quick settings (control centre) live in the shell as well.
hl.bind(mainMod .. " + shift + comma", hl.dsp.exec_cmd("qs ipc call settings toggle"))
-- Shell settings panel (bar widgets, appearance, system, session).
hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd("qs ipc call prefs toggle"))

-- Screenshot
hl.bind(mainMod .. " + s",
    hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh full"))
hl.bind(mainMod .. " + SHIFT + s",
    hl.dsp.exec_cmd(
        "~/.config/hypr/scripts/screenshot.sh area"))
hl.bind(mainMod .. " + CTRL + s",
    hl.dsp.exec_cmd(
    "~/.config/hypr/scripts/screenshot.sh window"))

hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + T", hl.dsp.layout("togglesplit")) -- dwindle only
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("nautilus --new-window"))

-- Scratchpad (special workspace)
hl.bind(mainMod .. " + grave", hl.dsp.exec_cmd("hyprctl dispatch togglespecialworkspace scratchpad"))
hl.bind(mainMod .. " + SHIFT + grave", hl.dsp.exec_cmd("hyprctl dispatch movetoworkspace special:scratchpad"))

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Vim-style focus (no Shift) + move window (with Shift).
-- NOTE: SUPER+L is the lock action above, so keeping it as "focus right" too
-- made one keypress lock *and* move focus. Right-focus moved to SUPER+SHIFT+L's
-- neighbour — SUPER+ALT+L — leaving the vim cluster otherwise intact.
hl.bind(mainMod .. " + h", hl.dsp.exec_cmd("hyprctl dispatch movefocus l"))
hl.bind(mainMod .. " + ALT + l", hl.dsp.exec_cmd("hyprctl dispatch movefocus r"))
hl.bind(mainMod .. " + k", hl.dsp.exec_cmd("hyprctl dispatch movefocus u"))
hl.bind(mainMod .. " + j", hl.dsp.exec_cmd("hyprctl dispatch movefocus d"))
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.exec_cmd("hyprctl dispatch movewindow l"))
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.exec_cmd("hyprctl dispatch movewindow r"))
hl.bind(mainMod .. " + SHIFT + K", hl.dsp.exec_cmd("hyprctl dispatch movewindow u"))
hl.bind(mainMod .. " + SHIFT + J", hl.dsp.exec_cmd("hyprctl dispatch movewindow d"))

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
  local key = i % 10 -- 10 maps to key 0
  hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
  hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness.
-- Volume keys drive Pipewire directly; the Quickshell bar shows its own OSD
-- on every volume/mute change.
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("sh -c 'pactl set-sink-mute @DEFAULT_SINK@ 0; pactl set-sink-volume @DEFAULT_SINK@ +1%'"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ -1%"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("pactl set-sink-mute @DEFAULT_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
-- Brightness: this desktop has no /sys/class/backlight (the old brightnessctl
-- binds were no-ops). External monitors are controlled with ddcutil, which is
-- also not installed; the binds are kept but guarded so they do nothing
-- gracefully rather than erroring on machines without the tool.
hl.bind("XF86MonBrightnessUp",
    hl.dsp.exec_cmd("sh -c 'command -v ddcutil >/dev/null && ddcutil setvcp 10 + 5 || true'"),
    { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",
    hl.dsp.exec_cmd("sh -c 'command -v ddcutil >/dev/null && ddcutil setvcp 10 - 5 || true'"),
    { locked = true, repeating = true })

-- Bare Print key also takes a screenshot (in addition to SUPER+S combos)
hl.bind("Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh full"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh area"))

-- Media keys are handled by the bar's MPRIS pill instead of playerctl (which is
-- not installed): SUPER+ALT+{p,n} drive the active player through the same
-- Quickshell object the pill uses, so the keys work without a second daemon.
hl.bind(mainMod .. " + ALT + p", hl.dsp.exec_cmd("qs ipc call media playpause"))
hl.bind(mainMod .. " + ALT + n", hl.dsp.exec_cmd("qs ipc call media next"))
-- XF86 keys that most keyboards send: route them through the bar as well.
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("qs ipc call media next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("qs ipc call media playpause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("qs ipc call media playpause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("qs ipc call media previous"),   { locked = true })
