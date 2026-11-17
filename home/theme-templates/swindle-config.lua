sloppy_focus              = true
bypass_surface_visibility = false
log_level                 = "error"

appearance = {
    -- Match the 1px outer border used by Wofi and the clipboard picker.
    inner_border_px    = 0,
    outer_border_px    = @BORDER_WIDTH@,
    gaps               = 10,
    smart_gaps         = false,
    root_color         = @BG_LUA@,
    inner_border_color = @BORDER_LUA@,
    inner_focus_color  = @FOCUS_LUA@,
    inner_urgent_color = @URGENT_LUA@,
    outer_border_color = @BORDER_LUA@,
    outer_focus_color  = @FOCUS_LUA@,
    outer_urgent_color = @URGENT_LUA@,
    fullscreen_bg      = @BG_LUA@,
    inactive_opacity   = 1.0,
    active_opacity     = 1.0,
    window_animations  = true,
    window_animation_duration_ms = 140,
    window_animation_scale = 0.88,
}
input = {
    repeat_rate             = 50,
    repeat_delay            = 225,
    tap_to_click            = true,
    tap_and_drag            = true,
    drag_lock               = true,
    natural_scrolling       = false,
    disable_while_typing    = true,
    left_handed             = false,
    middle_button_emulation = false,
    scroll_method           = "2fg",
    click_method            = "button_areas",
    accel_profile           = "adaptive",
    accel_speed             = 0.0,
    layout                  = "gb",
}

rules = {
--   { app_id = "Gimp", floating = true, monitor = -1 },
}

monitors = {
    { name = nil, mfact = 0.55, nmaster = 1, scale = 1.0,
      layout = "dwindle", x = -1, y = -1 },
}

autostart = {
    "dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_SESSION_TYPE XDG_CURRENT_DESKTOP",
    "theme-apply --default",
    "pgrep -f '[ /][d]unst( |$)' || dunst",
    "pgrep -f '(^|[ /])[w]aybar( |$)' || waybar",
    "pgrep -f '(^|[ /])[c]lipboard-watch( |$)' || clipboard-watch",
}

keybinds = {
    { mods = {"logo"},          key = "t",     action = "spawn",  args = {"foot"} },
    { mods = {"logo"},          key = "q",     action = "killclient" },
    { mods = {"logo"},          key = "a",     action = "spawn",  args = {"wofi", "--show", "drun"} },
    { mods = {"logo"},          key = "w",     action = "killclient" },
    { mods = {"logo"},          key = "v",     action = "spawn",  args = {"clipboard"} },
    { mods = {"logo"},          key = "f",     action = "togglefullscreen" },
    { mods = {"logo"},          key = "g",     action = "togglegaps" },
    { mods = {"logo"},          key = "h",     action = "focusdir", args = {"left"} },
    { mods = {"logo"},          key = "j",     action = "focusdir", args = {"down"} },
    { mods = {"logo"},          key = "k",     action = "focusdir", args = {"up"} },
    { mods = {"logo"},          key = "l",     action = "focusdir", args = {"right"} },
    { mods = {"logo", "shift"}, key = "H", action = "swapdir", args = {"left"} },
    { mods = {"logo", "shift"}, key = "J", action = "swapdir", args = {"down"} },
    { mods = {"logo", "shift"}, key = "K", action = "swapdir", args = {"up"} },
    { mods = {"logo", "shift"}, key = "L", action = "swapdir", args = {"right"} },
    { mods = {"logo", "ctrl"},  key = "Right", action = "spawn", args = {"workspace-next"} },
    { mods = {"logo", "ctrl"},  key = "Left", action = "spawn", args = {"workspace-previous"} },
    { mods = {"logo"},          key = "Tab",   action = "view" },
    { mods = {"logo"},          key = "0",      action = "view", args = {"all"} },
    { mods = {"logo", "shift"}, key = "e",    action = "quit" },
    { mods = {}, key = "XF86AudioRaiseVolume", action = "spawn", args = {"volume", "raise"} },
    { mods = {}, key = "XF86AudioLowerVolume", action = "spawn", args = {"volume", "lower"} },
    { mods = {}, key = "XF86AudioMute", action = "spawn", args = {"volume", "mute"} },
    { mods = {}, key = "XF86MonBrightnessUp", action = "spawn", args = {"brightness", "raise"} },
    { mods = {}, key = "XF86MonBrightnessDown", action = "spawn", args = {"brightness", "lower"} },
    { mods = {}, key = "Print", action = "spawn", args = {"scrot"} },
    { mods = {"logo", "shift"}, key = "t", action = "spawn", args = {"theme-switcher"} },
}

for i = 1, 9 do
    local key  = tostring(i)
    local mask = 1 << (i - 1)
    table.insert(keybinds, { mods = {"logo"}, key = key, action = "view", args = {tostring(mask)} })
    table.insert(keybinds, { mods = {"logo", "ctrl"}, key = key, action = "toggleview", args = {tostring(mask)} })
    table.insert(keybinds, { mods = {"logo", "shift"}, key = key, action = "tag", args = {tostring(mask)} })
    table.insert(keybinds, { mods = {"logo", "ctrl", "shift"}, key = key, action = "toggletag", args = {tostring(mask)} })
end

buttons = {
    { mods = {"logo"}, button = "left", action = "moveresize", args = {"move"} },
    { mods = {"logo"}, button = "middle", action = "togglefloating" },
    { mods = {"logo"}, button = "right", action = "moveresize", args = {"resize"} },
}
