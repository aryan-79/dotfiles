import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as QC
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.services
import qs.theme
import qs.ui

Scope {
    id: root

    Timer {
        id: hideTimer
        interval: 10000
        onTriggered: UiState.hideControlCenter()
    }

    Connections {
        target: UiState
        function onControlCenterShownChanged() {
            if (UiState.controlCenterShown)
                hideTimer.restart();
            else
                hideTimer.stop();
        }
    }

    IpcHandler {
        target: "controlcenter"

        function showMenu(): void {
            UiState.showControlCenter();
        }

        function hideMenu(): void {
            UiState.hideControlCenter();
        }

        function toggle(): void {
            UiState.controlCenterShown ? UiState.hideControlCenter() : UiState.showControlCenter();
        }
    }

    // ---------- Reusable inline components ----------

    component Tile: Rectangle {
        id: t
        property bool selected: false
        signal entered
        default property alias content: inner.data

        Layout.fillWidth: true
        radius: 16
        color: selected ? Theme.hover : Theme.surface
        implicitHeight: inner.implicitHeight + 24

        ColumnLayout {
            id: inner
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
        }

        HoverHandler {
            onHoveredChanged: if (hovered)
                t.entered()
        }
    }

    component IconBtn: Rectangle {
        id: b
        property string glyph: ""
        property bool active: false
        property int px: 20
        signal clicked

        implicitWidth: 36
        implicitHeight: 36
        radius: 10
        color: active ? Theme.accentMuted : (hh.hovered ? Theme.surface : Theme.bg)

        ThemedText {
            anchors.centerIn: parent
            text: b.glyph
            font.pixelSize: b.px
        }

        HoverHandler {
            id: hh
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: b.clicked()
        }
    }

    component SliderBar: Item {
        id: sb
        property real value: 0
        property bool dim: false
        signal moved(real v)

        implicitHeight: 16

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Theme.bg

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, sb.value))
                height: parent.height
                radius: height / 2
                color: sb.dim ? Theme.fgMuted : Theme.accent
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor

            function setFrom(x: real) {
                sb.moved(Math.max(0, Math.min(1, x / width)));
            }

            onPressed: mouse => setFrom(mouse.x)
            onPositionChanged: mouse => {
                if (pressed)
                    setFrom(mouse.x);
            }
        }
    }

    // ---------- Window ----------

    LazyLoader {
        active: UiState.controlCenterShown

        PanelWindow {
            id: win
            anchors.top: true
            anchors.bottom: true
            anchors.right: true
            margins.right: 30

            implicitWidth: layoutContainer.implicitWidth

            exclusiveZone: 0
            color: "transparent"

            WlrLayershell.namespace: "qs-control-center"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            // Tiles: 0 brightness, 1 volume, 2 power, 3 bluetooth, 4 wifi
            readonly property int tileCount: 5
            property int currentIndex: 0
            property int powerIndex: 0

            readonly property var powerEntries: [
                {
                    icon: "󰍁",
                    label: "Lock",
                    cmd: ["loginctl", "lock-session"]
                },
                {
                    icon: "󰗼",
                    label: "Logout",
                    cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"]
                },
                {
                    icon: "󰒲",
                    label: "Suspend",
                    cmd: ["systemctl", "suspend"]
                },
                {
                    icon: "󰜉",
                    label: "Reboot",
                    cmd: ["systemctl", "reboot"]
                },
                {
                    icon: "󰐥",
                    label: "Shutdown",
                    cmd: ["systemctl", "poweroff"]
                }
            ]

            SystemClock {
                id: clock
                precision: SystemClock.Minutes
            }

            Component.onCompleted: {
                SystemUsage.refreshBrightnessStatus();
                SystemUsage.active = true;
            }

            Component.onDestruction: {
                SystemUsage.active = Qt.binding(() => UiState.barShown);
            }

            function touch() {
                hideTimer.restart();
            }

            function runPower(i: int) {
                if (i < 0 || i >= powerEntries.length)
                    return;
                Quickshell.execDetached(powerEntries[i].cmd);
                UiState.hideControlCenter();
            }

            function openWifiManager() {
                Quickshell.execDetached(["ghostty", "-e", "impala"]);
                UiState.hideControlCenter();
            }

            function move(inc: bool) {
                currentIndex = inc ? (currentIndex + 1) % tileCount : (currentIndex - 1 + tileCount) % tileCount;
                touch();
            }

            function adjust(dir: int) {
                if (currentIndex === 0)
                    SystemUsage.changeBrightness(dir * 0.05);
                else if (currentIndex === 1)
                    Audio.changeVolume(dir * 0.05);
                else if (currentIndex === 2) {
                    const n = powerEntries.length;
                    powerIndex = (powerIndex + dir + n) % n;
                }
                touch();
            }

            function activate() {
                switch (currentIndex) {
                case 0:
                    break;
                case 1:
                    Audio.toggleMute();
                    break;
                case 2:
                    runPower(powerIndex);
                    return;
                case 3:
                    Bt.toggle();
                    break;
                case 4:
                    openWifiManager();
                    return;
                }
                touch();
            }

            Shortcut {
                sequences: ["Escape", "Q"]
                onActivated: UiState.hideControlCenter()
            }

            Shortcut {
                sequences: ["Up", "K"]
                onActivated: win.move(false)
            }

            Shortcut {
                sequences: ["Down", "J"]
                onActivated: win.move(true)
            }

            Shortcut {
                sequences: ["Left", "H"]
                onActivated: win.adjust(-1)
            }

            Shortcut {
                sequences: ["Right", "L"]
                onActivated: win.adjust(1)
            }

            Shortcut {
                sequences: ["Enter", "Return", "Space"]
                onActivated: win.activate()
            }

            Shortcut {
                sequences: ["G"]
                onActivated: win.currentIndex = 0
            }

            Shortcut {
                sequences: ["Shift+G"]
                onActivated: win.currentIndex = win.tileCount - 1
            }

            Shortcut {
                sequences: ["P"]
                enabled: media.player?.canTogglePlaying ?? false
                onActivated: {
                    media.player.togglePlaying();
                    win.touch();
                }
            }

            Shortcut {
                sequences: ["N"]
                enabled: media.player?.canGoNext ?? false
                onActivated: {
                    media.player.next();
                    win.touch();
                }
            }

            Shortcut {
                sequences: ["B"]
                enabled: media.player?.canGoPrevious ?? false
                onActivated: {
                    media.player.previous();
                    win.touch();
                }
            }
            Rectangle {
                id: layoutContainer
                anchors.centerIn: parent
                radius: 32
                color: Qt.alpha(Theme.surface, 0.7)
                border.color: Theme.infoMuted
                implicitWidth: content.implicitWidth + 40
                implicitHeight: content.implicitHeight + 40

                RowLayout {
                    id: content
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 20

                    // ================= LEFT: clock + calendar =================
                    Rectangle {
                        id: leftCol
                        Layout.preferredWidth: 280
                        Layout.alignment: Qt.AlignTop
                        radius: 16
                        color: Theme.surface
                        implicitHeight: leftInner.implicitHeight + 32

                        ColumnLayout {
                            id: leftInner
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 6

                            ThemedText {
                                Layout.fillWidth: true
                                text: Qt.formatTime(clock.date, "hh:mm AP")
                                font.pixelSize: 44
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: Qt.formatDate(clock.date, "dddd, MMMM d")
                                size: ThemedText.Size.Lg
                                color: Theme.fgMuted
                            }

                            Item {
                                Layout.preferredHeight: 12
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: Qt.formatDate(clock.date, "MMMM yyyy")
                                size: ThemedText.Size.Lg
                                color: Theme.accent
                            }

                            ColumnLayout {
                                id: cal
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 4

                                readonly property var loc: Qt.locale("en_US") // Sunday-first

                                QC.DayOfWeekRow {
                                    locale: cal.loc
                                    spacing: 4

                                    delegate: Item {
                                        id: dow
                                        required property var model
                                        implicitWidth: 32
                                        implicitHeight: 24

                                        ThemedText {
                                            anchors.centerIn: parent
                                            text: dow.model.narrowName
                                            size: ThemedText.Size.Xs
                                            color: Theme.fgMuted
                                        }
                                    }
                                }

                                QC.MonthGrid {
                                    id: grid
                                    locale: cal.loc
                                    month: clock.date.getMonth()
                                    year: clock.date.getFullYear()
                                    spacing: 4
                                    Layout.preferredHeight: 6 * 28 + 5 * 4 // fixed 6 rows, no layout jumps

                                    delegate: Rectangle {
                                        id: cell
                                        required property var model
                                        readonly property bool inMonth: model.month === grid.month

                                        implicitWidth: 32
                                        implicitHeight: 28
                                        radius: 8
                                        color: inMonth && model.today ? Theme.accent : "transparent"

                                        ThemedText {
                                            anchors.centerIn: parent
                                            visible: cell.inMonth
                                            text: cell.model.day
                                            size: ThemedText.Size.Sm
                                            color: cell.model.today ? Theme.bg : Theme.fg
                                        }
                                    }
                                }
                            }

                            Item {
                                Layout.preferredHeight: 8
                                visible: player !== null
                            }

                            Rectangle {
                                id: media
                                Layout.fillWidth: true
                                visible: player !== null
                                radius: 12
                                color: Theme.bg
                                implicitHeight: mediaRow.implicitHeight + 20

                                // Prefer a playing player, else the first one
                                readonly property var player: {
                                    const ps = Mpris.players.values;
                                    return ps.find(p => p.isPlaying) ?? ps[0] ?? null;
                                }

                                ColumnLayout {
                                    id: mediaRow
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Rectangle {
                                            implicitWidth: 48
                                            implicitHeight: 48
                                            radius: 8
                                            color: Theme.surface
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: media.player?.trackArtUrl ?? ""
                                                fillMode: Image.PreserveAspectCrop
                                                visible: status === Image.Ready
                                            }

                                            ThemedText {
                                                anchors.centerIn: parent
                                                text: "󰎆"
                                                font.pixelSize: 24
                                                color: Theme.fgMuted
                                                visible: !(media.player?.trackArtUrl)
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            ThemedText {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignLeft
                                                text: media.player?.trackTitle || "Unknown"
                                            }

                                            ThemedText {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignLeft
                                                size: ThemedText.Size.Sm
                                                color: Theme.fgMuted
                                                text: media.player?.trackArtist || media.player?.identity || ""
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 12

                                        IconBtn {
                                            glyph: "󰒮"
                                            enabled: media.player?.canGoPrevious ?? false
                                            opacity: enabled ? 1 : 0.4
                                            onClicked: {
                                                media.player.previous();
                                                win.touch();
                                            }
                                        }

                                        IconBtn {
                                            glyph: media.player?.isPlaying ? "󰏤" : "󰐊"
                                            active: media.player?.isPlaying ?? false
                                            enabled: media.player?.canTogglePlaying ?? false
                                            onClicked: {
                                                media.player.togglePlaying();
                                                win.touch();
                                            }
                                        }

                                        IconBtn {
                                            glyph: "󰒭"
                                            enabled: media.player?.canGoNext ?? false
                                            opacity: enabled ? 1 : 0.4
                                            onClicked: {
                                                media.player.next();
                                                win.touch();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ================= RIGHT: tiles =================
                    ColumnLayout {
                        id: rightCol
                        Layout.preferredWidth: 320
                        Layout.alignment: Qt.AlignTop
                        spacing: 10

                        // ---- Brightness ----
                        Tile {
                            selected: win.currentIndex === 0
                            onEntered: {
                                win.currentIndex = 0;
                                win.touch();
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                ThemedText {
                                    text: SystemUsage.getBrightnessIcon()
                                    font.pixelSize: 24
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignLeft
                                    text: "Brightness"
                                }

                                ThemedText {
                                    text: Math.round(SystemUsage.brightnessPerc * 100) + "%"
                                    color: Theme.fgMuted
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                IconBtn {
                                    glyph: "−"
                                    onClicked: {
                                        SystemUsage.changeBrightness(-0.05);
                                        win.touch();
                                    }
                                }

                                SliderBar {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    value: SystemUsage.brightnessPerc
                                    onMoved: v => {
                                        SystemUsage.setBrightness(v);
                                        win.touch();
                                    }
                                }

                                IconBtn {
                                    glyph: "+"
                                    onClicked: {
                                        SystemUsage.changeBrightness(0.05);
                                        win.touch();
                                    }
                                }
                            }
                        }

                        // ---- Volume ----
                        Tile {
                            selected: win.currentIndex === 1
                            onEntered: {
                                win.currentIndex = 1;
                                win.touch();
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                ThemedText {
                                    text: Audio.getAudioIcon()
                                    font.pixelSize: 24
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignLeft
                                    text: "Volume"
                                }

                                ThemedText {
                                    text: Math.round(Audio.volume * 100) + "%"
                                    color: Theme.fgMuted
                                    font.strikeout: Audio.muted
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                IconBtn {
                                    glyph: Audio.muted ? "󰝟" : "󰕾"
                                    active: Audio.muted
                                    onClicked: {
                                        Audio.toggleMute();
                                        win.touch();
                                    }
                                }

                                IconBtn {
                                    glyph: "−"
                                    onClicked: {
                                        Audio.changeVolume(-0.05);
                                        win.touch();
                                    }
                                }

                                SliderBar {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    value: Audio.volume
                                    dim: Audio.muted
                                    onMoved: v => {
                                        Audio.setVolume(v);
                                        win.touch();
                                    }
                                }

                                IconBtn {
                                    glyph: "+"
                                    onClicked: {
                                        Audio.changeVolume(0.05);
                                        win.touch();
                                    }
                                }
                            }
                        }

                        // ---- Power ----
                        Tile {
                            selected: win.currentIndex === 2
                            onEntered: {
                                win.currentIndex = 2;
                                win.touch();
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                visible: SystemUsage.hasBattery

                                ThemedText {
                                    text: SystemUsage.batteryIcon
                                    font.pixelSize: 24
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignLeft
                                    text: Math.round(SystemUsage.batteryPerc * 100) + "%" + (SystemUsage.charging ? "  charging" : "")
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: PowerProfiles.availableProfiles

                                    Rectangle {
                                        id: chip
                                        required property string modelData
                                        readonly property bool on: PowerProfiles.activeProfile === modelData

                                        Layout.fillWidth: true
                                        implicitHeight: 28
                                        radius: 10
                                        color: on ? Theme.accentMuted : (chipHover.hovered ? Theme.surface : Theme.bg)

                                        ThemedText {
                                            anchors.centerIn: parent
                                            text: chip.modelData
                                            size: ThemedText.Size.Xs
                                        }

                                        HoverHandler {
                                            id: chipHover
                                            cursorShape: Qt.PointingHandCursor
                                        }

                                        TapHandler {
                                            onTapped: {
                                                PowerProfiles.setProfile(chip.modelData);
                                                win.touch();
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: win.powerEntries

                                    IconBtn {
                                        required property var modelData
                                        required property int index

                                        Layout.fillWidth: true
                                        implicitHeight: 44
                                        px: 24
                                        glyph: modelData.icon
                                        active: win.currentIndex === 2 && win.powerIndex === index
                                        onClicked: win.runPower(index)
                                    }
                                }
                            }
                        }

                        // ---- Bluetooth ----
                        Tile {
                            selected: win.currentIndex === 3
                            onEntered: {
                                win.currentIndex = 3;
                                win.touch();
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                ThemedText {
                                    text: Bt.getIcon()
                                    font.pixelSize: 24
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    ThemedText {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignLeft
                                        text: "Bluetooth"
                                    }

                                    ThemedText {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignLeft
                                        size: ThemedText.Size.Sm
                                        color: Theme.fgMuted
                                        text: Bt.text + (Bt.connected && Bt.batteryAvailable ? "  ·  " + Math.round(Bt.battery * 100) + "%" : "")
                                    }
                                }

                                IconBtn {
                                    glyph: Bt.enabled ? "󰂯" : "󰂲"
                                    active: Bt.enabled
                                    onClicked: {
                                        Bt.toggle();
                                        win.touch();
                                    }
                                }
                            }

                            Repeater {
                                model: Bt.enabled && Bt.connectedDevice ? [Bt.connectedDevice] : []

                                Rectangle {
                                    id: dev
                                    required property var modelData

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    radius: 10
                                    color: devHover.hovered ? Theme.surface : Theme.bg

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10

                                        ThemedText {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignLeft
                                            size: ThemedText.Size.Sm
                                            text: dev.modelData.name
                                        }

                                        ThemedText {
                                            size: ThemedText.Size.Sm
                                            color: Theme.accent
                                            text: Bt.batteryAvailable ? Math.round(Bt.battery * 100) + "%" : "connected"
                                        }
                                    }

                                    HoverHandler {
                                        id: devHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    TapHandler {
                                        onTapped: {
                                            Bt.disconnect();
                                            win.touch();
                                        }
                                    }
                                }
                            }
                        }

                        // ---- Wi-Fi (status only) ----
                        Tile {
                            selected: win.currentIndex === 4
                            onEntered: {
                                win.currentIndex = 4;
                                win.touch();
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                ThemedText {
                                    text: Network.getWifiIcon(Network.wifiNet?.signalStrength ?? 0, Network.hasInternetAccess)
                                    font.pixelSize: 24
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    ThemedText {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignLeft
                                        text: Network.wifiNet?.name ?? (Network.wired ? "Wired" : "Disconnected")
                                    }

                                    RowLayout {
                                        spacing: 6

                                        Rectangle {
                                            implicitWidth: 8
                                            implicitHeight: 8
                                            radius: 4
                                            color: Network.hasInternetAccess ? Theme.accent : Theme.danger
                                        }

                                        ThemedText {
                                            size: ThemedText.Size.Sm
                                            color: Theme.fgMuted
                                            text: Network.hasInternetAccess ? "Internet" : "No internet"
                                        }
                                    }
                                }

                                Rectangle {
                                    implicitWidth: manageLabel.implicitWidth + 24
                                    implicitHeight: 32
                                    radius: 10
                                    color: manageHover.hovered ? Theme.surface : Theme.bg

                                    ThemedText {
                                        id: manageLabel
                                        anchors.centerIn: parent
                                        text: "Manage"
                                        size: ThemedText.Size.Sm
                                    }

                                    HoverHandler {
                                        id: manageHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    TapHandler {
                                        onTapped: win.openWifiManager()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
