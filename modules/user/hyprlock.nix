{ config, lib, theme, ... }:

# The lock screen. The shell starts it (Session.lock) with the config that
# matches the island's shape, after pointing ~/.cache/closs/lock-wallpaper at
# the current wallpaper. A plain lock glyph sits near the top -- hyprlock's
# shapes are plain rects, so it can't reproduce the real island's flared
# notch path, and a boxy approximation of it looked worse than no box at
# all. The password field sits at the bottom, under the user.
let
  rgb = hex: "rgb(${hex})";
  wallpaper = "${config.xdg.cacheHome}/closs/lock-wallpaper";

  settings = notch: {
    general = {
      hide_cursor = true;
      ignore_empty_input = true;
    };

    background = [
      {
        path = wallpaper;
        color = rgb theme.black;
        blur_passes = 3;
        blur_size = 10;
        brightness = 0.6;
      }
    ];

    image = [
      {
        path = "${../../assets/face.jpg}";
        size = 64;
        rounding = -1;
        border_size = 0;
        position = "0, 196";
        halign = "center";
        valign = "bottom";
      }
    ];

    label = [
      {
        # No shape behind this any more -- the real island uses a flared
        # bezier path hyprlock's rect-only shapes can't reproduce, and a
        # plain rounded box next to it just looked wrong. Plain glyph,
        # same spot regardless of notch/pill.
        #
        # This is the Material Symbols "lock" glyph as its own direct PUA
        # codepoint (U+E897), not the ligature text "lock" Icon.qml uses
        # elsewhere -- Qt resolves that ligature fine, but hyprlock renders
        # through Pango, which was showing the literal word "lock" instead
        # of substituting the icon.
        text = "";
        font_family = theme.font.icons;
        font_size = 18;
        color = rgb theme.fg;
        position = "0, 20";
        halign = "center";
        valign = "top";
      }
      {
        text = ''cmd[update:60000] echo "<span font_weight='600'>$(date +'%A, %B %-d')</span>"'';
        font_size = 22;
        font_family = theme.font.ui;
        color = "rgba(255, 255, 255, 0.85)";
        position = "0, -130";
        halign = "center";
        valign = "top";
      }
      {
        text = "<span font_weight='700'>$TIME</span>";
        font_size = 150;
        font_family = "${theme.font.rounded}";
        color = "rgba(255, 255, 255, 0.92)";
        shadow_passes = 2;
        shadow_size = 6;
        shadow_color = "rgba(0, 0, 0, 0.25)";
        position = "0, -160";
        halign = "center";
        valign = "top";
      }
      {
        text = "<span font_weight='600'>$USER</span>";
        font_size = 15;
        font_family = theme.font.ui;
        color = rgb theme.fg;
        position = "0, 160";
        halign = "center";
        valign = "bottom";
      }
    ];

    input-field = [
      {
        size = "240, 44";
        position = "0, 92";
        halign = "center";
        valign = "bottom";
        rounding = -1;
        outline_thickness = 0;
        inner_color = "rgba(0, 0, 0, 0.75)";
        font_color = rgb theme.fg;
        check_color = rgb theme.surface2;
        fail_color = rgb theme.red;
        dots_size = 0.22;
        dots_spacing = 0.4;
        dots_center = true;
        fade_on_empty = false;
        placeholder_text = "<span foreground='##${theme.fg_dim}'>Enter Password</span>";
        fail_text = "<span foreground='##${theme.red}'>Incorrect password</span>";
        font_family = theme.font.ui;
      }
    ];
  };

  render = notch: lib.hm.generators.toHyprconf { attrs = settings notch; };
in
{
  # installs hyprlock and its PAM-facing defaults; the configs below are
  # the ones actually used
  programs.hyprlock = {
    enable = true;
    settings = settings false;
  };

  xdg.configFile."hypr/hyprlock-pill.conf".text = render false;
  xdg.configFile."hypr/hyprlock-notch.conf".text = render true;
}
