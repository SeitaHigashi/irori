-- Guest Hyprland config of the dev VM (Hyprland 0.57: Lua only). ALT is the mod: Windows grabs
-- the Super key before it reaches the VNC viewer.

hl.monitor({ output = "Virtual-1", mode = "1920x1080@60", position = "0x0", scale = "1" })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "1" })

hl.config({
    cursor = { no_hardware_cursors = 1 },   -- VNC has no hardware cursor plane
    -- Blur behind the bar islands (namespace "qs-bar" set by WlrLayershell.namespace in the QML).
    decoration = { blur = { enabled = true, size = 8, passes = 2 } },
    -- Lets `pkill hyprlock` + a new hyprlock recover a lock from ssh while testing the power menu.
    misc = { allow_session_lock_restore = true },
    -- virtio-gpu's primary plane only takes XRGB8888, and by default 0.57 hides dmabuf formats KMS
    -- can't scan out, so GL clients (qs) got no alpha and the bar's clear area showed black.
    quirks = { skip_non_kms_dmabuf_formats = false },
})
hl.layer_rule({ match = { namespace = "qs-bar" }, blur = true, ignore_alpha = 0.1 })

hl.on("hyprland.start", function()
    hl.exec_cmd("awww-daemon")                         -- swww was renamed to awww upstream
    hl.exec_cmd("qs")
    hl.exec_cmd("wayvnc 0.0.0.0 5900")
    hl.exec_cmd("wl-paste --watch cliphist store")     -- clipboard history panel
    hl.exec_cmd("fcitx5 -d")                           -- IME indicator
    hl.exec_cmd("nm-applet --indicator --no-agent")    -- a tray item; --no-agent: irori asks for Wi-Fi passwords
end)

local mod = "ALT"
local function key(...) return table.concat({ ... }, " + ") end
local function qs(call) return hl.dsp.exec_cmd("qs ipc call " .. call) end

hl.bind(key(mod, "Return"), hl.dsp.exec_cmd("foot"))
hl.bind(key(mod, "Q"), hl.dsp.window.close())
hl.bind(key(mod, "SHIFT", "E"), hl.dsp.exit())
-- Launcher: Super alone (release) as designed; ALT+Space for VNC, where Windows eats Super.
-- Holding Super shows the keybind list instead (its release then only closes it); ALT+/ toggles it over VNC.
-- Another key or a Super + mouse button while Super is down: no list (an open one closes), no tap on release.
local super_down, super_used, super_list, super_held = false, false, false, false
local function run(call) hl.dispatch(qs(call)) end
local function super_use()
    if super_down and not super_used then
        super_used = true
        if super_list then super_list = false; run("keyhelp close") end
    end
end
hl.on("input.keyboard.key", function(keycode, _, state)
    if keycode == 133 or keycode == 134 then -- XKB Super_L / Super_R
        if state == 1 then super_down, super_used, super_list, super_held = true, false, false, false
        elseif state == 0 then
            -- Hyprland skips the release bind after a chord: close the list here too.
            if super_list then super_list = false; run("keyhelp close") end
            super_down = false
        end
    elseif state == 1 then
        super_use()
    end
end)
hl.bind(key("SUPER", "SUPER_L"), function()
    if not super_used then super_list, super_held = true, true; run("keyhelp open") end
end, { long_press = true })
hl.bind(key("SUPER", "SUPER_L"), function()
    run("keyhelp release " .. ((super_used or super_held) and '""' or "launcher"))
end, { release = true })
for _, b in ipairs({ "mouse:272", "mouse:273", "mouse:274" }) do
    hl.bind(key("SUPER", b), super_use, { non_consuming = true, description = "-" })
end
hl.bind(key(mod, "slash"), qs("keyhelp toggle"))
hl.bind(key(mod, "Space"), qs("launcher toggle"))
hl.bind(key("XF86AudioMute"), qs("audio mute toggle"))
hl.bind(key("XF86AudioMicMute"), qs("audio mic toggle"))
-- Clipboard history (Super+V; ALT+V over VNC) and screenshot / record (Print).
hl.bind(key("SUPER", "V"), qs("clipboard toggle"), { description = "irori: Clipboard history" })
hl.bind(key(mod, "V"), qs("clipboard toggle"))
hl.bind("Print", qs("capture toggle"))
hl.bind(key("SUPER", "SHIFT", "S"), qs("capture screenshot region"), { description = "irori: Region screenshot" })
hl.bind(key(mod, "SHIFT", "S"), qs("capture screenshot region"))
-- Display key: Extend / Mirror / External only / Built-in only (ALT+P over VNC).
hl.bind("XF86Display", qs("display cycle"))
hl.bind(key(mod, "P"), qs("display cycle"))
hl.bind(key(mod, "O"), qs("overview toggle"))
-- Alt+Tab: irori's switcher over every workspace (quickshell/services/Switcher.qml). The submap takes the
-- other keys while Alt is held; releasing Alt switches.
local tabbing = false
local function alttab(verb) hl.dispatch(hl.dsp.event("alttab " .. verb)) end
local function tab_end(verb)
    if not tabbing then return end
    tabbing = false
    hl.dispatch(hl.dsp.submap("reset"))
    alttab(verb)
end
local function tab_step(verb)
    if not tabbing then
        tabbing = true
        hl.dispatch(hl.dsp.submap("alttab"))
    end
    alttab(verb)
end
local function tab_binds()
    hl.bind("ALT + Tab", function() tab_step("next") end, { description = "Windows: Switch window" })
    hl.bind("ALT + SHIFT + Tab", function() tab_step("prev") end, { description = "Windows: Switch window" })
end
tab_binds()
hl.define_submap("alttab", function()
    tab_binds()
    hl.bind("ALT + Right", function() alttab("next") end)
    hl.bind("ALT + Left", function() alttab("prev") end)
    hl.bind("ALT + Q", function() alttab("close") end)
    hl.bind("ALT + Escape", function() tab_end("cancel") end)
end)
hl.on("input.keyboard.key", function(keycode, _, state)
    if state == 0 and (keycode == 64 or keycode == 108) then tab_end("commit") end -- XKB Alt_L / Alt_R
end)
-- Super leader (Super tap on seita-thinkpad): Dashboard; typing = search, again = hint mode.
hl.bind(key(mod, "semicolon"), qs("leader tap"))
