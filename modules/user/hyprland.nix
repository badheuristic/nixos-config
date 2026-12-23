{ config, pkgs, lib, theme, ... }:

# Hyprland, keyed to the same muscle memory as the old sway config
# (Corne home-row actions on Y/U/I/O/P, Q-T workspaces), with the
# Closs island handling every piece of shell UI.
#
# configType = "lua": Hyprland 0.57 moved its native config format to Lua
# and no longer auto-loads a classic hyprland.conf (it silently generates
# and loads its own stock hyprland.lua instead if one isn't already
# present, regardless of whether hyprland.conf exists). home-manager's
# hyprland module already knows how to render this same `settings`
# attrset as Lua -- each attribute becomes an `hl.<name>(...)` call --
# so this follows its schema instead of the old flat hyprlang one. See
# `wayland.windowManager.hyprland.settings` in the home-manager manual.
let
  qs = "${pkgs.quickshell}/bin/qs -c closs ipc call";
  # media keys: Spotify whenever it's running, else any player but a
  # browser (Zen registers as firefox.instance_*), so a paused video never
  # gets resumed by accident; matches services/Media.qml in the shell
  player = "playerctl -p spotify,%any -i firefox,chromium,zen,brave,vivaldi";
  rgba = hex: alpha: "rgba(${hex}${alpha})";
  argb = hex: "0xFF${hex}"; # hyprtoolkit.conf wants 0xAARRGGBB, always opaque here

  # Super+Space: hop between tiled and floating windows (sway's focus mode_toggle)
  focusModeToggle = pkgs.writeShellScript "hypr-focus-mode-toggle" ''
    if [ "$(${pkgs.hyprland}/bin/hyprctl activewindow -j | ${pkgs.jq}/bin/jq -r .floating)" = "true" ]; then
      ${pkgs.hyprland}/bin/hyprctl dispatch cyclenext tiled
    else
      ${pkgs.hyprland}/bin/hyprctl dispatch cyclenext floating
    fi
  '';

  screenshotDir = "${config.home.homeDirectory}/Pictures/screenshots";

  # ── Lua config helpers ────────────────────────────────────────────────
  toLua = lib.generators.toLua { };
  li = lib.generators.mkLuaInline;
  # A dispatcher call: `dsp "window.close" null` -> hl.dsp.window.close()
  # `dsp "exec_cmd" "kitty"` -> hl.dsp.exec_cmd("kitty"). `args` goes
  # through the same toLua as everything else, so strings/tables/numbers
  # all render (and escape) correctly without hand-rolled Lua string
  # literals.
  dsp = path: args: li "hl.dsp.${path}(${lib.optionalString (args != null) (toLua args)})";
  # A bind entry: keys are "MOD + MOD + Key" (Hyprland's new join syntax,
  # replacing the old "mod, key" comma form).
  bind = keys: dispatcher: { _args = [ keys dispatcher ]; };
  bindOpts = keys: dispatcher: opts: { _args = [ keys dispatcher opts ]; };

  mod = "SUPER";
  modShift = "${mod} + SHIFT";
in
{
  wayland.windowManager.hyprland = {
    enable = true;
    # Use the compositor + portal from the NixOS module (programs.hyprland)
    package = null;
    portalPackage = null;
    # Export the full session environment (PATH, XDG_DATA_DIRS, ...) so the
    # island's systemd service sees the same apps and icons as the desktop.
    systemd.variables = [ "--all" ];
    configType = "lua";

    settings = {
      env = [ { _args = [ "CLAUDE_PASSWORD_STORE" "gnome-libsecret" ]; } ];

      monitor = [
        { output = "eDP-1"; mode = "2560x1600@165"; position = "0x0"; scale = 1; }
        { output = "HDMI-A-1"; mode = "1920x1080@60"; position = "auto-right"; scale = 1; }  # TV: 4K 60 Hz gives no picture; 1080p 60 Hz chosen over 4K 30 Hz (frame generation needs 60)
        { output = ""; mode = "preferred"; position = "auto"; scale = 1; }
      ];

      device = [
        { name = "elan9008:00-04f3:43c7-stylus"; output = "eDP-1"; }
        # L+R = middle click, on the built-in touchpad only (see input.touchpad).
        { name = "asustek-computer-inc.-gz302ea-keyboard-touchpad"; middle_button_emulation = true; }
      ];

      gesture = [
        { fingers = 3; direction = "horizontal"; action = "workspace"; }
      ];

      # ── Look and feel: general/decoration/animations(enabled)/dwindle/
      # group/misc/cursor/ecosystem/input all go through one hl.config() ──
      config = {
        general = {
          gaps_in = 6;
          gaps_out = 12;
          border_size = 1;
          # A hairline, not a highlight: focus is shown by dimming the rest.
          col = {
            active_border = rgba "ffffff" "26";
            inactive_border = rgba "ffffff" "0d";
          };
          resize_on_border = true;
          # Lets fullscreen games skip the wait for vsync (a frame or more of
          # input lag). Only windows matched by the "games-immediate" rule tear.
          # Off: on the TV (no VRR) a game that asks to tear (LarpCity does) shows a torn, half-updated band.
          allow_tearing = false;
          layout = "dwindle";
        };

        decoration = {
          rounding = theme.radius.window;
          rounding_power = 3; # closer to Apple's continuous corners
          active_opacity = 1.0;
          inactive_opacity = 1.0;

          # Focus through light, not colour
          dim_inactive = true;
          dim_strength = 0.12;
          dim_special = 0.35;
          dim_around = 0.4;

          blur = {
            enabled = true;
            size = 8;
            passes = 3;
            noise = 0.01;
            vibrancy = 0.18;
            popups = true;
          };

          shadow = {
            enabled = true;
            range = 28;
            render_power = 3;
            offset = "0 8";
            color = rgba theme.shadow "70";
            color_inactive = rgba theme.shadow "40";
          };
        };

        animations.enabled = true;

        dwindle = {
          preserve_split = true;
          smart_split = false;
        };

        group = {
          col = {
            border_active = rgba "ffffff" "26";
            border_inactive = rgba "ffffff" "0d";
          };
          groupbar = {
            font_family = theme.font.ui;
            font_size = 11;
            height = 20;
            gradients = false;
            indicator_height = 0;
            rounding = 6;
            col = {
              active = rgba theme.surface2 "ff";
              inactive = rgba theme.bg_alt "ff";
            };
            text_color = rgba theme.fg "ff";
          };
        };

        misc = {
          disable_hyprland_logo = true;
          disable_splash_rendering = true;
          force_default_wallpaper = 0;
          background_color = "0x${theme.black}";
          focus_on_activate = true;
          # If hyprlock crashes, a new one can take the lock over
          # (hyprctl --instance 0 dispatch exec hyprlock from a TTY).
          allow_session_lock_restore = true;
          # Variable refresh rate for fullscreen windows only (games), so the 165 Hz panel follows the game's frame rate.
          vrr = 2;
        };

        cursor.no_hardware_cursors = true;

        ecosystem = {
          no_update_news = true;
          no_donation_nag = true;
        };

        input = {
          kb_layout = "us";
          repeat_delay = 200;
          repeat_rate = 50;
          follow_mouse = 1;
          sensitivity = 0;
          touchpad = {
            natural_scroll = true;
            disable_while_typing = true;
            tap_to_click = true;
            # Despite living under `touchpad`, Hyprland applies this to every
            # pointer, and libinput then holds each left/right press back 50 ms
            # to see if the other button follows. On a mouse that turns a quick
            # click into a zero-length one, which games drop. Off globally; the
            # touchpad opts back in through its `device` entry above.
            middle_button_emulation = false;
          };
        };
      };

      # ── Animation curves + leaves (separate from hl.config() under lua) ─
      curve = [
        # No overshoot on open: a springy pop-in grows past its tile and
        # overlaps the neighbour that is still shrinking out of the way.
        # Neighbours move a touch faster than the new window grows, and
        # the new window fades in, so the two never visibly overlap.
        { _args = [ "spring" { type = "bezier"; points = [ [ 0.32 1.22 ] [ 0.42 1.0 ] ]; } ]; }
        { _args = [ "emphasized" { type = "bezier"; points = [ [ 0.2 0.0 ] [ 0.0 1.0 ] ]; } ]; }
        { _args = [ "accel" { type = "bezier"; points = [ [ 0.3 0.0 ] [ 0.8 0.15 ] ]; } ]; }
        { _args = [ "linear" { type = "bezier"; points = [ [ 0 0 ] [ 1 1 ] ]; } ]; }
      ];

      animation = [
        { leaf = "windowsIn"; enabled = true; speed = 4; bezier = "emphasized"; style = "popin 85%"; }
        { leaf = "fadeIn"; enabled = true; speed = 3.5; bezier = "emphasized"; }
        { leaf = "windowsOut"; enabled = true; speed = 2.5; bezier = "accel"; style = "popin 90%"; }
        { leaf = "windowsMove"; enabled = true; speed = 3.5; bezier = "emphasized"; }
        { leaf = "border"; enabled = true; speed = 4; bezier = "emphasized"; }
        { leaf = "fade"; enabled = true; speed = 3; bezier = "emphasized"; }
        { leaf = "fadeDim"; enabled = true; speed = 4; bezier = "emphasized"; }
        { leaf = "layers"; enabled = true; speed = 3.5; bezier = "emphasized"; style = "fade"; }
        { leaf = "workspaces"; enabled = true; speed = 4.5; bezier = "emphasized"; style = "slide"; }
        { leaf = "specialWorkspace"; enabled = true; speed = 4.5; bezier = "emphasized"; style = "slidevert"; }
      ];

      # ── Rules ──────────────────────────────────────────────────────────
      window_rule = [
        { name = "suppress-all-maximize"; match = { class = ".*"; }; suppress_event = "maximize"; }
        {
          name = "fix-xwayland-drags";
          match = {
            class = "^$"; title = "^$"; xwayland = true; float = true;
            fullscreen = false; pin = false;
          };
          no_focus = true;
        }
        { name = "pip"; match = { title = "^(Picture-in-Picture)$"; }; float = true; pin = true; }
        {
          name = "floating-utils";
          match.class = "^(pavucontrol|org.pulseaudio.pavucontrol|nmgui|.blueman-manager-wrapped|blueman-manager)$";
          float = true; size = "720 520"; center = true;
        }
        { name = "portal-gtk"; match.class = "^(xdg-desktop-portal-gtk)$"; float = true; center = true; }
        {
          name = "kdeconnect";
          match.class = "^(org.kde.kdeconnect.app)$";
          float = true; size = "900 640"; center = true;
        }
        { name = "game-windows"; match.title = "^(game-.*)$"; float = true; size = "1920 1080"; }
        # Proton/Heroic games (XWayland class steam_app_<id>): present frames
        # immediately instead of on vsync. Needs general.allow_tearing.
        { name = "games-immediate"; match.class = "^(steam_app_.*)$"; immediate = true; }
        # Games run through umu/Proton without a Steam app id (LarpCity) open tiled; start them fullscreen
        # so variable refresh (misc.vrr = 2, fullscreen only) engages.
        { name = "proton-game-fullscreen"; match.class = "^(steam_app_default|larp\\.exe)$"; fullscreen = true; }
        { name = "swayimg"; match.class = "^(swayimg)$"; float = true; size = "1400 900"; center = true; }
      ];

      layer_rule = [
        # The island animates itself; don't let Hyprland fade it twice.
        { name = "closs-no-anim"; match.namespace = "^(closs.*)$"; no_anim = true; }
        { name = "wvkbd-above-lock"; match.namespace = "wvkbd"; above_lock = 2; }
      ];

      # ── Binds ──────────────────────────────────────────────────────────
      bind =
        [
          # Apps
          (bind "${mod} + Return" (dsp "exec_cmd" "kitty"))
          (bind "${mod} + B" (dsp "exec_cmd" "zen-beta"))
          (bind "${mod} + Y" (dsp "exec_cmd" "nautilus"))

          # The island (Hyprland global shortcuts registered by the shell)
          (bind "${mod} + D" (dsp "global" "closs:launcher"))
          (bind "${mod} + V" (dsp "global" "closs:clipboard"))
          (bind "${mod} + A" (dsp "global" "closs:control"))
          (bind "${mod} + X" (dsp "global" "closs:tray"))
          (bind "${mod} + N" (dsp "global" "closs:calendar"))
          (bind "${mod} + apostrophe" (dsp "global" "closs:pomodoro"))
          (bind "${mod} + S" (dsp "global" "closs:dashboard"))
          (bind "${mod} + G" (dsp "global" "closs:wallpaper"))
          (bind "${mod} + Escape" (dsp "global" "closs:power"))
          (bind "${mod} + M" (dsp "global" "closs:lock"))
          (bind "XF86Launch3" (dsp "global" "closs:armoury")) # Armoury Crate key (KEY_PROG3)
          (bind "${mod} + semicolon" (dsp "global" "closs:armoury"))
          (bind "${mod} + minus" (dsp "exec_cmd" "${player} play-pause"))

          # Session
          (bind "${modShift} + Escape" (dsp "exit" null))

          # Corne home-row actions (Y U I O P)
          (bind "${mod} + U" (dsp "window.float" { action = "toggle"; }))
          (bind "${mod} + I" (dsp "window.fullscreen" null))
          (bind "${mod} + O" (dsp "layout" "togglesplit")) # flip split orientation
          (bind "${mod} + P" (dsp "window.close" null))
          (bind "${mod} + Space" (dsp "exec_cmd" "${focusModeToggle}"))

          # Focus / move (vim keys + arrows)
          (bind "${mod} + H" (dsp "focus" { direction = "left"; }))
          (bind "${mod} + J" (dsp "focus" { direction = "down"; }))
          (bind "${mod} + K" (dsp "focus" { direction = "up"; }))
          (bind "${mod} + L" (dsp "focus" { direction = "right"; }))
          (bind "${mod} + Left" (dsp "focus" { direction = "left"; }))
          (bind "${mod} + Down" (dsp "focus" { direction = "down"; }))
          (bind "${mod} + Up" (dsp "focus" { direction = "up"; }))
          (bind "${mod} + Right" (dsp "focus" { direction = "right"; }))
          (bind "${modShift} + H" (dsp "window.move" { direction = "left"; }))
          (bind "${modShift} + J" (dsp "window.move" { direction = "down"; }))
          (bind "${modShift} + K" (dsp "window.move" { direction = "up"; }))
          (bind "${modShift} + L" (dsp "window.move" { direction = "right"; }))
          (bind "${modShift} + Left" (dsp "window.move" { direction = "left"; }))
          (bind "${modShift} + Down" (dsp "window.move" { direction = "down"; }))
          (bind "${modShift} + Up" (dsp "window.move" { direction = "up"; }))
          (bind "${modShift} + Right" (dsp "window.move" { direction = "right"; }))

          (bind "${mod} + Z" (dsp "submap" "resize"))

          # Scratchpad
          (bind "${modShift} + F" (dsp "window.move" { workspace = "special:scratch"; silent = true; }))
          (bind "${mod} + F" (dsp "workspace.toggle_special" "scratch"))

          # Screenshots
          (bind "${mod} + C" (dsp "exec_cmd" ''grim -g "$(slurp -d)" - | wl-copy''))
          (bind "${modShift} + C" (dsp "exec_cmd" "grim - | wl-copy"))
          (bind "Print" (dsp "exec_cmd" "mkdir -p ${screenshotDir} && grim ${screenshotDir}/$(date +%Y%m%d-%H%M%S).png"))

          (bind "${modShift} + G" (dsp "reload_config" null))

          # Workspaces: Q W E R T = 1-5, number row = 1-10.
          (bind "${mod} + mouse_down" (dsp "focus" { workspace = "e+1"; }))
          (bind "${mod} + mouse_up" (dsp "focus" { workspace = "e-1"; }))
        ]
        ++ (lib.concatLists (lib.imap1
          (i: key: [
            (bind "${mod} + ${key}" (dsp "focus" { workspace = i; }))
            (bind "${modShift} + ${key}" (dsp "window.move" { workspace = i; }))
          ])
          [ "Q" "W" "E" "R" "T" ]))
        ++ (lib.concatLists (lib.genList
          (i:
            let
              ws = i + 1;
              key = toString (lib.mod ws 10);
            in
            [
              (bind "${mod} + ${key}" (dsp "focus" { workspace = ws; }))
              (bind "${modShift} + ${key}" (dsp "window.move" { workspace = ws; }))
            ])
          10))
        ++ [
          # Repeatable, and allowed on the lock screen
          (bindOpts "XF86AudioRaiseVolume" (dsp "exec_cmd" "${qs} osd volumeUp") { locked = true; repeating = true; })
          (bindOpts "XF86AudioLowerVolume" (dsp "exec_cmd" "${qs} osd volumeDown") { locked = true; repeating = true; })
          (bindOpts "XF86MonBrightnessUp" (dsp "exec_cmd" "${qs} osd brightnessUp") { locked = true; repeating = true; })
          (bindOpts "XF86MonBrightnessDown" (dsp "exec_cmd" "${qs} osd brightnessDown") { locked = true; repeating = true; })
          # Software binds (the Flow's hardware keys don't always emit events)
          (bindOpts "${mod} + period" (dsp "exec_cmd" "${qs} osd volumeUp") { locked = true; repeating = true; })
          (bindOpts "${mod} + comma" (dsp "exec_cmd" "${qs} osd volumeDown") { locked = true; repeating = true; })
          (bindOpts "${mod} + bracketright" (dsp "exec_cmd" "${qs} osd brightnessUp") { locked = true; repeating = true; })
          (bindOpts "${mod} + bracketleft" (dsp "exec_cmd" "${qs} osd brightnessDown") { locked = true; repeating = true; })

          (bindOpts "XF86AudioMute" (dsp "exec_cmd" "${qs} osd volumeMute") { locked = true; })
          (bindOpts "XF86AudioMicMute" (dsp "exec_cmd" "${qs} osd micMute") { locked = true; })
          (bindOpts "${mod} + slash" (dsp "exec_cmd" "${qs} osd volumeMute") { locked = true; })
          (bindOpts "XF86AudioPlay" (dsp "exec_cmd" "${player} play-pause") { locked = true; })
          (bindOpts "XF86AudioPause" (dsp "exec_cmd" "${player} play-pause") { locked = true; })
          (bindOpts "XF86AudioNext" (dsp "exec_cmd" "${player} next") { locked = true; })
          (bindOpts "XF86AudioPrev" (dsp "exec_cmd" "${player} previous") { locked = true; })

          (bindOpts "${mod} + mouse:272" (dsp "window.drag" null) { mouse = true; })
          (bindOpts "${mod} + mouse:273" (dsp "window.resize" null) { mouse = true; })
        ];
    };

    submaps.resize.settings.bind = [
      (bindOpts "H" (dsp "window.resize" { x = -80; y = 0; }) { repeating = true; })
      (bindOpts "J" (dsp "window.resize" { x = 0; y = 80; }) { repeating = true; })
      (bindOpts "K" (dsp "window.resize" { x = 0; y = -80; }) { repeating = true; })
      (bindOpts "L" (dsp "window.resize" { x = 80; y = 0; }) { repeating = true; })
      (bindOpts "Left" (dsp "window.resize" { x = -80; y = 0; }) { repeating = true; })
      (bindOpts "Down" (dsp "window.resize" { x = 0; y = 80; }) { repeating = true; })
      (bindOpts "Up" (dsp "window.resize" { x = 0; y = -80; }) { repeating = true; })
      (bindOpts "Right" (dsp "window.resize" { x = 80; y = 0; }) { repeating = true; })
      (bind "Return" (dsp "submap" "reset"))
      (bind "Escape" (dsp "submap" "reset"))
      (bind "${mod} + Z" (dsp "submap" "reset"))
    ];
  };

  home.packages = with pkgs; [ playerctl jq grim slurp ];

  # Hyprtoolkit (hyprland-share-picker and friends) defaults to a jarring
  # bright-mint accent; match it to the Closs palette instead.
  xdg.configFile."hypr/hyprtoolkit.conf".text = ''
    background = ${argb theme.bg}
    base = ${argb theme.surface}
    alternate_base = ${argb theme.surface2}
    text = ${argb theme.fg}
    bright_text = ${argb theme.fg}
    link_text = ${argb theme.blue}
    accent = ${argb theme.primary}
    accent_secondary = ${argb theme.primary_hi}
    rounding_large = ${toString theme.radius.card}
    rounding_small = ${toString theme.radius.control}
    font_family = ${theme.font.ui}
    font_family_monospace = ${theme.font.mono}
  '';
}
