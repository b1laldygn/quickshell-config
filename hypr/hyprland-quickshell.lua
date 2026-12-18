------------------
---- MONITORS ----
------------------

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_THEME", "Bibata-Original-Ice")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Original-Ice")
hl.env("HYPRCURSOR_SIZE", "24")

hl.env("QT_QPA_PLATFORMTHEME", "qt5ct")
hl.env("GTK_THEME", "Adwaita-dark")


-------------------
---- AUTOSTART ----
-------------------

-- exec-once karşılıkları (yalnızca Hyprland başlangıcında çalışır)
hl.on("hyprland.start", function()
    hl.exec_cmd("QUICKSHELL_LOCK_ON_START=1 quickshell -c myconfig")

    hl.exec_cmd("hyprctl setcursor Bibata-Original-Ice 24")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("blueman-applet")

    hl.exec_cmd("hypridle")
    -- hl.exec_cmd("hyprpaper")
    hl.exec_cmd("xfsettingsd")
    hl.exec_cmd("sh -c 'if command -v swww-daemon >/dev/null 2>&1; then exec swww-daemon --quiet; elif command -v awww-daemon >/dev/null 2>&1; then exec awww-daemon --quiet; fi'")

    -- Systemd ve D-Bus ortam değişkenlerini aktar
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")

    -- PipeWire ve WirePlumber servislerini Hyprland ile başlat
    hl.exec_cmd("systemctl --user restart pipewire pipewire-pulse wireplumber")
end)

-- exec karşılıkları (her yapılandırma yüklenmesinde/yenilenmesinde çalışır)
hl.exec_cmd('gsettings set org.gnome.desktop.interface gtk-theme "Adwaita-dark"')
hl.exec_cmd('gsettings set org.gnome.desktop.interface color-scheme "prefer-dark"')


-----------------------
---- CONFIG & LOOK ----
-----------------------

hl.config({
    input = {
        kb_layout          = "tr",
        kb_variant         = "",
        numlock_by_default = true,
        follow_mouse       = 1,
    },

    dwindle = {
        -- pseudotile seçeneği Hyprland 0.57+ sürümünde kaldırıldı; gerekirse window_rule içinde pseudo = true kullanabilirsiniz
        preserve_split = true,
        force_split    = 0,
    },

    general = {
        gaps_in     = 5,
        gaps_out    = 10,
        border_size = 2,
        col = {
            active_border   = "rgba(ffffffaa)",
            inactive_border = "rgba(595959aa)",
        },
        layout = "dwindle",
    },

    decoration = {
        rounding         = 12,
        active_opacity   = 1.0,
        inactive_opacity = 0.96,

        blur = {
            enabled           = true,
            size              = 6,
            passes            = 2,
            new_optimizations = true,
            ignore_opacity    = true,
        },

        shadow = {
            enabled      = true,
            range        = 16,
            render_power = 3,
            color        = "rgba(00000044)",
        },
    },

    animations = {
        enabled = true,
    },
})


--------------------
---- ANIMATIONS ----
--------------------

hl.curve("easeOutQuint", { type = "bezier", points = { { 0.22, 1.0 }, { 0.36, 1.0  } } })
hl.curve("fluentDecel",  { type = "bezier", points = { { 0.0,  0.2 }, { 0.1,  1.0  } } })
hl.curve("smoothSpring", { type = "bezier", points = { { 0.16, 1.0 }, { 0.3,  1.0  } } })
hl.curve("snappy",       { type = "bezier", points = { { 0.05, 0.9 }, { 0.1,  1.04 } } })

hl.animation({ leaf = "windowsIn",        enabled = true, speed = 4, bezier = "snappy",       style = "popin 86%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 3, bezier = "fluentDecel",  style = "popin 88%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 4, bezier = "smoothSpring", style = "slide" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 3, bezier = "easeOutQuint" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 3, bezier = "fluentDecel" })
hl.animation({ leaf = "border",           enabled = true, speed = 5, bezier = "easeOutQuint" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 5, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4, bezier = "easeOutQuint", style = "slidevert" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 3, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 2, bezier = "fluentDecel",  style = "fade" })


---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER"

hl.bind(mainMod .. " + T",      hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + Q",      hl.dsp.window.close())
hl.bind(mainMod .. " + D",      hl.dsp.exec_cmd("quickshell -c myconfig ipc call launcher toggle"))
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd("thunar"))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("firefox"))
hl.bind(mainMod .. " + A",      hl.dsp.exec_cmd("quickshell -c myconfig ipc call overview toggle"))
hl.bind(mainMod .. " + L",      hl.dsp.exec_cmd("quickshell -c myconfig ipc call lock lock"), { description = "Lock Screen" })
hl.bind(mainMod .. " + S",      hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh full"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh region"))
hl.bind(mainMod .. " + CTRL + S",  hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh window"))
hl.bind(mainMod .. " + V",      hl.dsp.exec_cmd("quickshell -c myconfig ipc call clipboard toggle"))
hl.bind(mainMod .. " + ESCAPE", hl.dsp.exec_cmd("quickshell -c myconfig ipc call powermenu toggle"))
hl.bind(mainMod .. " + period", hl.dsp.exec_cmd("quickshell -c myconfig ipc call keybinds toggle"))
hl.bind(mainMod .. " + comma",  hl.dsp.exec_cmd("quickshell -c myconfig ipc call settings toggle"))
hl.bind("ALT + Tab",            hl.dsp.exec_cmd("quickshell -c myconfig ipc call alttab next"))
hl.bind("ALT + SHIFT + Tab",    hl.dsp.exec_cmd("quickshell -c myconfig ipc call alttab prev"))
hl.bind("ALT + Alt_L",          hl.dsp.exec_cmd("quickshell -c myconfig ipc call alttab commit"), { release = true })

for i = 1, 10 do
    local key = i % 10 -- 10 -> 0 tuşu
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + F",             hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.move({ workspace = "e-1" }))
hl.bind(mainMod .. " + space",         hl.dsp.exec_cmd("/home/bilal/.config/hypr/scripts/toggle-float.sh"), { description = "Toggle Floating" })

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind(mainMod .. " + left",  hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.window.move({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.window.move({ direction = "down" }))

-- Arkaplan
hl.bind("SUPER + W", hl.dsp.exec_cmd("quickshell -c myconfig ipc call wallpaper toggle"))

-- Ses Denetimi (PulseAudio / pactl)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ +5%"),      { repeating = true, locked = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ -5%"),      { repeating = true, locked = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("pactl set-sink-mute @DEFAULT_SINK@ toggle"),     { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("pactl set-source-mute @DEFAULT_SOURCE@ toggle"), { locked = true })

-- Parlaklık Denetimi (brightnessctl)
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set +5%"), { repeating = true, locked = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { repeating = true, locked = true })


----------------------
---- WINDOW RULES ----
----------------------

-- Float Pencere Boyut Kuralları (ilk açılışta float olanlar için)
hl.window_rule({
    name   = "float-terminal-size-center",
    match  = { float = true, class = "^(foot|kitty|Alacritty)$" },
    size   = "860 540",
    center = true,
})

hl.window_rule({
    name   = "float-thunar-size-center",
    match  = { float = true, class = "^(thunar|Thunar)$" },
    size   = "1000 640",
    center = true,
})


------------------
---- GESTURES ----
------------------

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})
