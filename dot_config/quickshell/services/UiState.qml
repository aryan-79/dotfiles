pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    property bool barShown: true
    property bool powermenuShown: false
    property bool wallpaperSwitcherShown: false
    property bool controlCenterShown: false

    function showBar(){
        barShown = true
    }

    function hideBar(){
        barShown = false
    }

    function showPowermenu(){
        powermenuShown = true
    }

    function hidePowermenu(){
        powermenuShown = false
    }

    function showWallpaperSwitcher(){
        wallpaperSwitcherShown = true
    }

    function hideWallpaperSwitcher(){
        wallpaperSwitcherShown = false
    }

    function hideControlCenter(){
        controlCenterShown = false
    }

    function showControlCenter(){
        controlCenterShown = true
    }
}
