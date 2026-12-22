-- Project Aether: Hyprland 0.57+ (Lua)
-- aether-shell starts Waybar plus the Quickshell workspace overview (default), or the persistent
-- Quickshell sidebar; change it with `aetherctl shell waybar|sidebar|toggle`.
local aether_shell = (os.getenv("HOME") or "") .. "/.local/bin/aether-shell"
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct:qt6ct")
hl.env("XCURSOR_THEME", "Adwaita")
hl.env("XCURSOR_SIZE", "24")
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
hl.config({
    general = { gaps_in = 5, gaps_out = 10, border_size = 2,
        ["col.active_border"] = "rgba(7aa2f7ff)",
        ["col.inactive_border"] = "rgba(414868ff)" },
    decoration = { rounding = 10 },
    master = { orientation = "center", mfact = 0.34 },
    scrolling = { column_width = 0.333, focus_fit_method = 1 },
    misc = { disable_splash_rendering = true, disable_hyprland_logo = true },
    input = { kb_layout = "@KEYBOARD@", touchpad = { natural_scroll = true, tap_to_click = true } },
})
hl.on("hyprland.start", function()
    hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme prefer-dark")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-dark")
    hl.exec_cmd(aether_shell .. " start")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY && systemctl --user start aether-clipboard.service")
    hl.exec_cmd("systemctl --user daemon-reload && hypridle")
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("swaync")
    hl.exec_cmd("swayosd-server")
    hl.exec_cmd("nm-applet --indicator")
    hl.exec_cmd("systemctl --user start hyprpolkitagent.service")
end)
hl.bind("SUPER + Return", hl.dsp.exec_cmd("kitty"))
hl.bind("SUPER + D", hl.dsp.exec_cmd("rofi -show drun"))
hl.bind("SUPER + E", hl.dsp.exec_cmd("thunar"))
hl.bind("SUPER + B", hl.dsp.exec_cmd("firefox"))
hl.bind("SUPER + Q", hl.dsp.window.close())
-- Clipboard history popup (press again or Esc to close).
hl.bind("SUPER + V", hl.dsp.exec_cmd((os.getenv("HOME") or "") .. "/.local/bin/aether-tools clipboard"))
hl.bind("SUPER + SHIFT + V", hl.dsp.window.float())
hl.bind("SUPER + F", function()
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle", layout_aware = false }))
end)
-- Monocle hides non-focused tiled windows, so use its layout dispatcher.
local function cycle_window(forward)
    local ws = hl.get_active_special_workspace() or hl.get_active_workspace()
    if ws and ws.tiled_layout == "monocle" then
        hl.dispatch(hl.dsp.layout(forward and "cyclenext" or "cycleprev"))
    else
        hl.dispatch(hl.dsp.window.cycle_next({ next = forward }))
    end
end
hl.bind("SUPER + Tab", function() cycle_window(true) end)
hl.bind("SUPER + SHIFT + Tab", function() cycle_window(false) end)
hl.bind("SUPER + SHIFT + Q", hl.dsp.exit())
hl.bind("SUPER + L", hl.dsp.exec_cmd("hyprlock"))
-- Workspace overview (works with both shells). Super + 1..9 below switches instantly.
hl.bind("SUPER + O", hl.dsp.exec_cmd(aether_shell .. " overview"))
-- macOS style: four fingers up opens the overview, four fingers down closes it (natural scrolling).
hl.gesture({ fingers = 4, direction = "up", action = function() hl.exec_cmd(aether_shell .. " overview open") end })
hl.gesture({ fingers = 4, direction = "down", action = function() hl.exec_cmd(aether_shell .. " overview close") end })
hl.bind("Print", hl.dsp.exec_cmd("grim -g \"$(slurp)\" - | wl-copy"))
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("swayosd-client --output-volume +5 --max-volume 100"), { repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("swayosd-client --output-volume -5"), { repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"))
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("swayosd-client --brightness +5"), { repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("swayosd-client --brightness -5"), { repeating = true })
-- Cycle the current workspace layout (Hyprland 0.57+ workspace rules).
local layouts = { "dwindle", "master", "scrolling", "monocle" }
local function cycle_layout()
    local ws = hl.get_active_special_workspace() or hl.get_active_workspace()
    if not ws then return end
    local next_layout = layouts[1]
    for i, layout in ipairs(layouts) do
        if layout == ws.tiled_layout then
            next_layout = layouts[i % #layouts + 1]
            break
        end
    end
    -- Numbered workspaces must be addressed by ID, not name:<number>.
    local selector = ws.addressable_name or ws.config_name
    if ws.id and ws.id > 0 and not ws.special then
        selector = tostring(ws.id)
    elseif not selector then
        selector = ws.special and tostring(ws.name) or "name:" .. tostring(ws.name)
    end
    hl.workspace_rule({ workspace = selector, layout = next_layout })
    hl.notification.create({ text = "Layout: " .. next_layout, timeout = 1800 })
end
hl.bind("SUPER + T", cycle_layout)
hl.bind("SUPER + SHIFT + T", function()
    local ws = hl.get_active_special_workspace() or hl.get_active_workspace()
    if not ws then return end
    if ws.tiled_layout == "dwindle" then
        hl.dispatch(hl.dsp.layout("togglesplit"))
    elseif ws.tiled_layout == "master" then
        hl.dispatch(hl.dsp.layout("orientationcycle center left top right bottom"))
    elseif ws.tiled_layout == "scrolling" then
        hl.dispatch(hl.dsp.layout("colresize +conf"))
    end
end)

-- Directional pane manipulation.
local pane_directions = {
    { key = "Left", direction = "left", x = -40, y = 0 },
    { key = "Right", direction = "right", x = 40, y = 0 },
    { key = "Up", direction = "up", x = 0, y = -40 },
    { key = "Down", direction = "down", x = 0, y = 40 },
}
for _, pane in ipairs(pane_directions) do
    hl.bind("SUPER + " .. pane.key, hl.dsp.focus({ direction = pane.direction }))
    hl.bind("SUPER + SHIFT + " .. pane.key, hl.dsp.window.swap({ direction = pane.direction }))
    hl.bind("SUPER + CTRL + " .. pane.key, hl.dsp.window.resize({ x = pane.x, y = pane.y, relative = true }), { repeating = true })
    hl.bind("SUPER + ALT + " .. pane.key, hl.dsp.window.move({ direction = pane.direction }))
end
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Physical number keys avoid the Hungarian keyboard's shifted symbols.
for i = 1, 9 do
    local key = "code:" .. tostring(i + 9)
    hl.bind("SUPER + " .. key, hl.dsp.focus({ workspace = tostring(i) }))
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = tostring(i) }))
end
