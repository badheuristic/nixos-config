pragma Singleton

import QtQuick
import Quickshell

// Manual refresh-rate toggle for the panel. There's no Hyprland dispatcher
// for monitor keywords (only for monitor *dispatches*), so this shells out
// to hyprctl directly, same as Brightness/NightLight do for their tools.
Singleton {
    id: root

    readonly property string output: "eDP-1"
    readonly property string resolution: "2560x1600"
    property int hz: 180

    function apply(): void {
        Quickshell.execDetached(["hyprctl", "keyword", "monitor", root.output + "," + root.resolution + "@" + root.hz + ",0x0,1"]);
    }

    function set(newHz: int): void {
        hz = newHz;
        apply();
    }

    function toggle(): void {
        set(hz === 180 ? 60 : 180);
    }
}
