import Qt.labs.platform as Platform
import org.kadenza.app

// Shows that Kadenza is running, also when its window is closed.
Platform.SystemTrayIcon {
    id: tray

    required property var window // Main.qml

    // The first time that the window goes away, it is not obvious where it went.
    function explain() {
        if (String(ViewSettings.value("backgroundExplained", false)) === "true") {
            return;
        }
        ViewSettings.setValue("backgroundExplained", true);
        showMessage(qsTr("Kadenza keeps running"),
            qsTr("Click its icon in the system tray to bring it back. You can turn this off with Keep Running in Background in the File menu."));
    }

    visible: window.keepRunning
    icon.name: "software.dutch.Kadenza"
    tooltip: Player.trackId ? [Player.title, Player.artist].filter(Boolean).join(" - ") : qsTr("Kadenza")

    onActivated: reason => {
        if (reason === Platform.SystemTrayIcon.Trigger) {
            window.toggleWindow();
        } else if (reason === Platform.SystemTrayIcon.MiddleClick && Player.trackId) {
            Player.playPause();
        }
    }

    menu: Platform.Menu {
        Platform.MenuItem {
            text: Player.playing ? qsTr("Pause") : qsTr("Play")
            icon.name: Player.playing ? "media-playback-pause" : "media-playback-start"
            enabled: Player.trackId.length > 0
            onTriggered: Player.playPause()
        }
        Platform.MenuItem {
            text: qsTr("Previous")
            icon.name: "media-skip-backward"
            enabled: Player.trackId.length > 0 && !Player.live
            onTriggered: Player.command("previous", {})
        }
        Platform.MenuItem {
            text: qsTr("Next")
            icon.name: "media-skip-forward"
            enabled: Player.trackId.length > 0 && !Player.live
            onTriggered: Player.command("next", {})
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: qsTr("Show Kadenza")
            onTriggered: tray.window.bringBack()
        }
        Platform.MenuItem {
            text: qsTr("Quit")
            icon.name: "application-exit"
            onTriggered: Qt.quit()
        }
    }
}
