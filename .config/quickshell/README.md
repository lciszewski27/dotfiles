# Quickshell bar + session

Quickshell session shell: bar + notifications + power menu + lockscreen +
quick settings + idle policy (replaces removed
`~/.config/waybar`, `~/.config/dunst`, `~/.config/wlogout`, `hyprlock`,
hypridle). Module order, glyphs and interactions kept, with
**Matugen-generated colours**: every colour lives in `Theme.qml`, regenerated on
each wallpaper change, and the glass surfaces derive from the Base16 palette.

## Run it

```sh
QS_ICON_THEME=Papirus-Dark qs   # icon theme env is required: without it all
                                # theme icons render as placeholders
# or
qs                      # uses ~/.config/quickshell/shell.qml
# or
qs -c default
```

Autostart in `~/.config/hypr/modules/exec.lua`:

```lua
hl.exec_cmd("QS_ICON_THEME=Papirus-Dark quickshell")
```

Hyprland-side (already applied):
- `keybinds.lua`: volume media keys call `pactl` directly (bar OSD reacts
  itself); `playerctl` media keys use the bar media OSD; SUPER+L runs
  `qs ipc call lock lock` (quickshell lock), SUPER+Q runs
  `qs ipc call power toggle` (quickshell power menu), SUPER+W runs
  `qs ipc call wallpaper toggle` (wallpaper picker).
- No `dunst` / `waybar` / `wlogout` / `hyprlock` / `awww-daemon` autostart —
  quickshell owns notifications, bar, power menu, lock and background.
- polkit-gnome's autostart in `exec.lua` is commented out — the bar is the
  polkit agent now. If auth prompts ever stop appearing, make sure no other
  agent (polkit-gnome, hyprpolkitagent) is running: two agents can't register.
- Blur rule uses `namespace = "quickshell-bar"` (plus `quickshell-wlogout`,
  `quickshell-notify`, `quickshell-osd`) in `~/.config/hypr/modules/rules.lua`.

## Files

| File | Role |
| --- | --- |
| `shell.qml` | Shell root, bar layer-shell panel, IPC handlers, overlay wiring |
| `Surface.qml` | Shared glass card (tint + border + highlight) behind every floating element |
| `QuickState.qml` | Singleton: quick-settings open flag |
| `QuickPanel.qml` | Quick settings: toggles, power profile, audio, now-playing, session |
| `QuickModule.qml` | Control-centre pill: the CachyOS mark opens Quick Settings |
| `QTile.qml` | One quick-settings tile (glyph, title, state dot) |
| `NightLightState.qml` | hyprsunset control + light/dark scheme switch |
| `IdleState.qml` | Idle policy: dim → lock → DPMS (replaces hypridle) |
| `DimLayer.qml` | Idle dim overlay |
| `OsdState.qml` | Singleton: volume/media/keyboard OSD state + Hyprland event bridge |
| `OsdWindow.qml` | Top-centre OSD stack (volume, media, caps lock, layout) |
| `MediaState.qml` | Singleton: which player is active + transport (used by keys and pill) |
| `Toast.qml` | One notification card, incl. inline reply |
| `TrayMenu.qml` | DBusMenu popover for tray right-click menus |
| `Theme.qml` | **Matugen output** — Base16 + Material 3 colours and fonts |
| `Pill.qml` | Shared pill, tooltip, hover/click/wheel handling |
| `TooltipPopup.qml` | Matugen-styled tooltip in its own popup window (fade/hang timers, screen-safe anchor) |
| `CalendarDialog.qml` | Interactive month calendar popup (Qt `MonthGrid` / `DayOfWeekRow`) |
| `Workspaces.qml` | `hyprland/workspaces` (1–5 always, 6–10 only when used, Chinese numerals, scroll) |
| `MprisModule.qml` | `mpris` (title/artist, player icons, wheel = prev/next) |
| `TrayModule.qml` | Tray pill: glass Surface around `TrayRow` |
| `TrayRow.qml` | StatusNotifier icons (activate / secondary / DBusMenu) |
| `CountdownModule.qml` | Port of the Go `countdown` module |
| `WeatherModule.qml` | Port of the Go `weather` module |
| `BluetoothModule.qml` | `bluetooth` (label + dialog; click opens, middle toggles power) |
| `BluetoothDialog.qml` | Bluetooth popover: power/scan toggles, device list, connect/pair/forget |
| `AudioModule.qml` | `pulseaudio` + `pulseaudio/slider` via Pipewire (slider inside the pill) |
| `NetworkModule.qml` | `network` via Quickshell.Networking (label + dialog + live speeds) |
| `NetSpeed.qml` | Singleton: per-second up/down rates from `/proc/net/dev` for the tooltip |
| `NetworkDialog.qml` | Network popover: Wi-Fi toggle, wired status, networks, PSK entry |
| `NotifyState.qml` | Singleton session state: notification history, unread count, DND, toasts |
| `OsdState.qml` | Singleton volume/mute state driving the OSD overlay |
| `BellModule.qml` | Notification bell (unread badge) + history dialog with DND + clear-all |
| `LockState.qml` | Singleton: lock flag + PAM authentication (config `login`); unlocks only on PAM success |
| `LockScreen.qml` | Per-screen `WlSessionLockSurface` hosting the lock UI |
| `LockContent.qml` | Lock UI: staggered fade-and-rise entrance, clock, avatar, password pill (previewable standalone) |
| `PolkitDialog.qml` | Centered polkit prompt: action, message, error, password, cancel/submit |
| `WallpaperState.qml` | Singleton: wallpaper list, apply (save + matugen + reload), restore on start |
| `WallpaperLayer.qml` | Desktop background on the Background layer (crossfade + grow, no daemon) |
| `WallpaperPicker.qml` | Centered thumbnail grid over ~/Pictures/Wallpapers (`qs ipc call wallpaper …`) |
| `PowerState.qml` | Singleton: overlay open flag + session actions (quickshell-owned, ex-wlogout) |
| `Wlogout.qml` | Fullscreen session overlay: dim + frosted blur, 5 PNG-icon buttons, S/R/E/H/L |
| `DialogWindow.qml` | Shared Matugen card shell for the Bluetooth/Network popovers |
| `ToggleSwitch.qml` | Shared on/off toggle used by the dialogs |
| `ClockModule.qml` | `clock` (time normally, full date on hover) + calendar popup |
| `Ui.js` | Pure JS ports of the Go helpers (tables, formats, icon maps) |

## Colours from Matugen

1. Template: `~/.config/matugen/templates/quickshell.qml`
2. Output: `~/.config/quickshell/Theme.qml`
3. Registered in `~/.config/matugen/config.toml`:

```toml
[templates.quickshell]
input_path = '~/.config/matugen/templates/quickshell.qml'
output_path = '~/.config/quickshell/Theme.qml'
```

Regenerate everything with `matugen image <wallpaper>` (or your existing
theme-change script). The panel watches its files, so a regenerated
`Theme.qml` is picked up by hot reload.

Slots used by the panel. Every glass role is an **alias of a Base16 slot**, so
the bar, popovers, OSDs and toasts all re-theme together from one wallpaper:

| Role | Base16 slot |
| --- | --- |
| `glass` (pill/card tint) | `base01` |
| `glassRaised` (raised cards, hover) | `base02` |
| `glassBorder` | `base03` |
| `accentSoft` | `base04` |
| `glassTextDim` | `base05` |
| `glassText` | `base06` |
| `accent` | `base07` |
| `base08` | error/urgent colour |

Alpha is never baked into `Theme.qml` (matugen regenerates it and must stay
opaque). Translucency lives in `Surface.qml`, which every pill, popover, OSD and
toast builds on:
- `tintOpacity` — how much wallpaper shows through a bar pill (0.62)
- `raised: true` — popovers/toasts use `base02` for more body
- a 1px white top highlight reads as a glass edge

Hyprland's blur rules match the same layer namespaces (`quickshell-bar`,
`quickshell-notify`, `quickshell-quick`,
`quickshell-wallpaper`, `quickshell-osd`, `quickshell-polkit`,
`quickshell-wlogout`), so the frosted effect and the tints tune together.

## Ported Go modules

The modules that used to be provided by `~/.config/waybar/scripts/waybar-modules`
(`~/Projects/Active/go-waybar`) no longer need to be spawned. Their logic was
ported to `Ui.js` + QML:

| Go source | Quickshell equivalent | Behaviour kept |
| --- | --- | --- |
| `modules/weather/weather.go` | `WeatherModule.qml` + `Ui.parseWeather` | wttr.in `?0qnT`, icon map, framed tooltip, 30 min interval |
| `modules/updates/updates.go` | `UpdatesModule.qml` + `Ui.drawTable` | checkupdates / yay / flatpak, 5 min cache, per-manager tables, `none/few/some/many` classes |
| `modules/countdown/countdown.go` | `CountdownModule.qml` + `Ui.applyFormat` | target parsing, all format tokens/presets, status classes, Matura target |
| `utils/ui/table.go` | `Ui.drawTable` | Unicode box-drawing tables with Nerd Font width handling |

Waybar arguments map to properties at the top of each module file, e.g.
`targetText`, `targetLabel`, `formatString` in `CountdownModule.qml` and `city`
in `WeatherModule.qml`.

## Glass bar and quick settings

The bar is a row of glass pills on the wallpaper (no full-width strip). Each
module renders through `Pill.qml`, which is a `Surface`, so hover, tint and the
Matugen tooltip are identical everywhere.

Left group: `[updates] [control centre] [mpris]`; right group:
`[tray] [countdown] [weather] [bluetooth] [volume] [network] [bell] [clock]`.

The **control centre** pill uses the CachyOS mark as its icon. The distributor
ships it as a Nerd Font private-use glyph (U+F385), so it is declared once in
`Theme.qml` as `glyphCachy` and takes the theme colour like any text — no image
asset and no extra bar element. The wallpaper-derived Base16 palette
drives all of it (see *Colours from Matugen* above).

The **wallpaper picker** (`SUPER+W`) is a window-switcher style strip rather
than a grid: large previews, the focused one outlined in accent with its
neighbours dimmed, `←/→` to preview, `Enter` to apply, `Esc` to cancel. The
current wallpaper carries a "current" badge and starts focused.

Quick settings (`SUPER+SHIFT+,` or `qs ipc call settings toggle`): Wi-Fi,
Bluetooth, do-not-disturb, night-light, light/dark and power-profile tiles;
volume with a device picker; a now-playing card with album art and transport;
and a session row (lock / wallpaper / suspend). Tiles read live state from the
owning service singleton, so nothing can drift from `nmcli` or `bluetoothctl`.

- Night light needs `hyprsunset` (started lazily on first enable). Without it
  the tile says so instead of silently doing nothing.
- Power mode cycles Saver → Balanced → Performance and is disabled when the
  hardware has no performance profile.

## Idle and session

`IdleState.qml` replaces hypridle with one `IdleMonitor` and chained timers:

- 5 min — dim overlay (`DimLayer.qml`), any input clears it
- 10 min — PAM lockscreen
- 20 min — DPMS off (panel off, session still locked)

An idle-inhibit or a fullscreen window keeps the session awake. Suspend waits
for `WlSessionLock.secure` before calling `systemctl suspend`, so the login
manager never resumes into an unlocked session.

## OSDs and keyboard state

`OsdState.qml` watches Hyprland's `caps_lock` and `activelayout` events and
drives `OsdWindow.qml`: volume/media on one pill, CAPS LOCK / layout on a second
so a volume change cannot hide the caps cue.

## Interactions

- Workspaces: slots 1–5 are always visible; 6–10 appear only while a
  workspace occupies them. Click to activate, scroll to move `e+1` / `e-1`.
- MPRIS: click to play/pause, scroll for previous/next
- Bluetooth: left click opens the device dialog (power/scan, connected +
  paired devices, connect/disconnect, pair/forget), middle click toggles
  power, right click opens Bluetooth settings
- Volume: the slider lives inside the same pill as the icon and slides out
  to the right on hover (the icon stays anchored so hover does not flicker).
  Click toggles mute, scroll or drag changes volume by 2% steps, right click
  opens `pavucontrol -t 4`. Pipewire nodes are bound with `PwObjectTracker`
  so writes actually reach the default sink.
- Tray icons sit in the same rounded pill as the other modules; tooltips are
  rendered in a separate popup window so they are never clipped by the thin
  panel surface. Box-drawing (mono) tooltips never wrap; prose tooltips wrap
  at 380px.
- Network: left click opens the network dialog (Wi-Fi toggle, wired status,
  network list with signal strength, connect/disconnect/forget and a password
  prompt for secured networks), middle click opens `nmtui`, right click opens
  Wi-Fi settings. The tooltip ends with a live `↓ / ↑` line sampled every
  second from `/proc/net/dev`
- Notifications: the bar owns `org.freedesktop.Notifications` (dunst removed).
  Toasts
  slide in top-right with urgency colours, an expiry progress bar and action
  buttons; critical ones stick until dismissed. The bell pill shows the
  unread count — left click opens the history (DND toggle, clear-all, click
  an entry to dismiss it), middle/right click toggles do-not-disturb
- Volume OSD: any Pipewire volume/mute change (bar slider, media keys,
  `pavucontrol`) flashes a top-center pill with icon, bar and percentage
  for 1.5s. Media OSD exists too (track + play/pause on MPRIS changes) but
  is off by default (`mediaOsd` in `OsdState.qml`) — the MPRIS pill already
  shows the track, and a popup on every video start is noise
- Power: no pill in the bar (SUPER+Q runs wlogout directly). The Quickshell
  twin still exists — `qs ipc call power toggle` opens the fullscreen
  overlay (same five buttons, PNG icons from `~/.config/wlogout/icons/`,
  hover style, S/R/E/H/L keybinds and loginctl commands), Esc or
  click-outside cancels. Layer namespace is `quickshell-wlogout` with a
  blur rule
- Lockscreen: the bar is also the screen locker (`WlSessionLock` + PAM,
  Matugen-themed — clock, avatar, password pill, replaces hyprlock). SUPER+L runs
  `qs ipc call lock lock`. Unlock needs your user password; PAM failures show
  in the pill and re-arm automatically. Escape hatch: Ctrl+Alt+F3, log in,
  `pkill -x quickshell` — the compositor releases the lock when its client dies
- Polkit: the bar is the authentication agent (themed prompt, replaces
  polkit-gnome, which must stay off — see below). Only one agent may register,
  so if prompts never appear, check no other agent is running. The overlay is
  keyboard-focusable with autofocus on the password field (Esc cancels,
  Enter submits) — required for layer-shell key delivery
- Wallpaper: the background is painted by Quickshell itself (Background layer,
  crossfade + slight grow on change — no daemon). SUPER+W opens a thumbnail
  grid over `~/Pictures/Wallpapers` — mouse or arrows/Enter, Esc closes;
  picking one saves it to `wallpaper.conf` (restored at shell start), runs
  matugen exactly like `theme-chnage.sh` does for the current color scheme,
  and reloads Hyprland config-only for the new accent. IPC:
  `qs ipc call wallpaper toggle|apply|refresh`
- Clock: the pill shows the time; hovering swaps it for the full date
  (`2026年11月26日 00:50`) inside the pill. Left click opens an interactive month calendar (arrows to change
  month, `Today`, click a day to select) using the system locale; right or
  middle click opens date/time settings
- Updates: click opens a terminal running `yay -Syu` and `flatpak update`
- Weather: click opens `v2.wttr.in` in Ghostty

## Differences from Waybar

- The volume slider expands inside the volume pill on hover instead of a
  separate always-visible slider.
- The network context menu is replaced by the network dialog (plus the same
  mouse-button shortcuts for settings/`nmtui`).
- The calendar is an interactive single-month popup instead of Waybar's
  year-popup calendar; the clock shows no sun/moon glyph — hover swaps the
  time for the date inside the pill.
- Hover tooltips use Quickshell's `PopupWindow` pattern so they are not
  clipped by the thin panel and fade in/out smoothly. Width is measured per
  line (a hidden `NoWrap` text) and capped at 380px — `TextMetrics` sums all
  lines and previously produced 640px-wide tooltips.
- Layout is one layer-shell surface per screen, namespace `quickshell-bar`,
  layer `Top`. The panel sits 5px below the top edge and tiled windows start
  5px below the bar, so the wallpaper strips above and below match. (That
  takes `exclusiveZone: 25`, not 33: Hyprland adds `gaps_out` plus the window
  frame on top of the zone.) The left and right groups are anchored to their screen edges and workspaces
  are centred; the 24px pills sit evenly inside the 28px panel.
- All panel text uses a semibold (DemiBold) 14px weight/size; tooltips are
  12px semibold.
