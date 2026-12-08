-- Kitty replaced ghostty; match both so a stray ghostty still gets the same
-- treatment while the new terminal is covered.
hl.window_rule({
  match = {
    class = "^(kitty|com\\.mitchellh\\.ghostty)$"
  },
  opacity = 0.9
})

-- Dialogs / tools float above tiling
hl.window_rule({
  match = { class = "org.pulseaudio.pavucontrol" },
  float = true,
})
hl.window_rule({
  match = { class = "pavucontrol" },
  float = true,
})
hl.window_rule({
  match = { class = "blueman-manager" },
  float = true,
})
hl.window_rule({
  match = { class = "nm-connection-editor" },
  float = true,
})
hl.window_rule({
  match = { class = "nwg-look" },
  float = true,
})
hl.window_rule({
  match = { class = "xdg-desktop-portal-gtk" },
  float = true,
})
hl.window_rule({
  match = { title = "Picture-in-Picture" },
  float = true,
  pin = true,
})

-- Blur layer-shell surfaces (bar, notifications, popovers, power menu)
--
-- no_anim on the bar and the wallpaper is deliberate: the `popin` style on
-- the layersIn animation leaves a layer-shell surface stuck at alpha 0
-- (invisible) when the surface is mapped at startup. The bar is excluded
-- so it cannot be blanked, and the wallpaper is excluded because a 92%
-- scale of a fullscreen image reads as a glitch, not a pop.
hl.layer_rule({
  match = { namespace = "quickshell-bar" },
  blur = true,
  ignore_alpha = 0.3,
  no_anim = true,
})
hl.layer_rule({
  match = { namespace = "awww-daemon" },
  no_anim = true,
})
hl.layer_rule({
  match = { namespace = "^quickshell-notify$" },
  blur = true,
  -- Force blur behind the translucent popup. A low threshold like 0.3 leaves
  -- the surface effectively opaque, i.e. no visible blur. Do not set xray:
  -- xray skips every tiled window and samples only the wallpaper, so a
  -- notification over an app would show the app's text sharp.
  ignore_alpha = 0.3,
})
hl.layer_rule({
  match = { namespace = "^quickshell-wlogout$" },
  blur = true,
  ignore_alpha = 0.05,
  xray = false,
})

-- The launcher is a card-sized layer surface, so its body gets a real frosted
-- blur. force it through the 74% tint like the notification popups.
hl.layer_rule({
  match = { namespace = "^quickshell-launcher$" },
  blur = true,
  ignore_alpha = 0.3,
  no_anim = true,
})

-- Settings panel: large frosted card over the session, like the launcher.
hl.layer_rule({
  match = { namespace = "^quickshell-prefs$" },
  blur = true,
  ignore_alpha = 0.3,
  no_anim = true,
})

-- Every other floating quickshell card blurs what is behind it. The tints are
-- translucent (0.55-0.96), so a low `ignore_alpha` is enough; forcing
-- ignore_alpha = true on these would blur the wallpaper through text and hurt
-- legibility (the notification rule above is the deliberate exception).
hl.layer_rule({
  match = { namespace = "^quickshell-(quick|overview|wallpaper|osd|polkit)$" },
  blur = true,
  ignore_alpha = 0.4,
  no_anim = true,
})
