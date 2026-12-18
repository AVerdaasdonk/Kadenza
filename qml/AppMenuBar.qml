import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kadenza.app

// Everything the application can do, in a menu bar or in the menu of a single button.
QQC2.MenuBar {
    id: bar

    required property var window // Main.qml
    readonly property var page: window.pageStack.currentItem
    readonly property var viewAction: page?.viewAction ?? null
    readonly property var sortAction: page?.sortAction ?? null
    readonly property bool playing: Player.trackId.length > 0
    readonly property var song: ({ // what is playing, as made by Format.item()
        itemId: Player.trackId, type: Player.trackId.startsWith("i.") ? "library-songs" : "songs", href: "",
        name: Player.title, subtitle: Player.artist, album: Player.album, artwork: Player.artwork,
        duration: Player.duration, playable: true
    })

    property bool shown: String(ViewSettings.value("menuBar", false)) === "true"

    property bool gapless: String(ViewSettings.value("gapless", true)) !== "false"

    function toggleGapless() {
        gapless = !gapless;
        ViewSettings.setValue("gapless", gapless);
        Player.command("gapless", { on: gapless });
    }

    // Holds the menus while the bar is hidden. Their shortcuts work in either place.
    readonly property QQC2.Menu buttonMenu: QQC2.Menu {
        margins: 0 // stay inside the window
        closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutsideParent // the button closes it too
        onClosed: if (bar.window.globalDrawer.modal) bar.window.globalDrawer.close()
    }

    function placeMenus() {
        buttonMenu.close();
        while (shown && buttonMenu.count > 0) {
            addMenu(buttonMenu.takeMenu(0));
        }
        while (!shown && count > 0) {
            buttonMenu.addMenu(takeMenu(0));
        }
    }

    function openButtonMenu(button) {
        if (buttonMenu.opened) {
            buttonMenu.close();
        } else if (button.visible) {
            buttonMenu.popup(button, 0, button.height);
        } else { // in a sidebar that is closed
            buttonMenu.popup(window.contentItem, 0, 0);
        }
    }

    Component.onCompleted: placeMenus()

    function toggle() {
        shown = !shown;
        ViewSettings.setValue("menuBar", shown);
        Qt.callLater(placeMenus); // not while one of them is handling a click
        if (!shown) {
            window.showPassiveNotification(qsTr("Press Ctrl+M to show the menu bar again."));
        }
    }

    function changeVolume(step) {
        Player.command("volume", { volume: Math.max(0, Math.min(1, Player.volume + step)) });
    }

    visible: shown
    height: visible ? implicitHeight : 0 // the window reserves room for it

    // One of several choices, or something that is on or off.
    component Choice: QQC2.MenuItem {
        property bool on
        signal chosen
        checkable: true
        checked: on
        onTriggered: {
            chosen();
            checked = Qt.binding(() => on); // a click replaces the binding
        }
    }

    component Layout: Choice {
        property string name
        property bool possible: true
        enabled: bar.viewAction !== null && possible
        on: bar.viewAction?.mode === name
        onChosen: bar.viewAction.choose(name)
    }

    component Repeat: Choice {
        property int mode
        on: Player.repeat === mode
        onChosen: Player.command("repeat", { mode: mode })
    }

    QQC2.Menu {
        title: qsTr("&File")
        QQC2.Action {
            text: qsTr("New Playlist…")
            icon.name: "list-add"
            shortcut: "Ctrl+N"
            enabled: Player.authorized
            onTriggered: bar.window.editPlaylists(null)
        }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { action: bar.window.accountAction }
        QQC2.MenuSeparator {}
        Choice {
            text: qsTr("Keep Running in Background")
            on: bar.window.keepRunning
            onChosen: bar.window.toggleKeepRunning()
        }
        QQC2.Action {
            text: qsTr("Quit")
            icon.name: "application-exit"
            shortcut: StandardKey.Quit
            onTriggered: Qt.quit()
        }
    }

    QQC2.Menu {
        title: qsTr("&View")
        Layout { name: "grid"; text: qsTr("Grid"); possible: bar.viewAction?.hasGrid ?? false }
        Layout { name: "list"; text: qsTr("List") }
        Layout { name: "details"; text: qsTr("Details"); possible: bar.viewAction?.hasDetails ?? false }
        QQC2.MenuSeparator {}
        QQC2.Menu {
            id: sortMenu
            title: qsTr("Sort By")
            enabled: bar.sortAction?.visible ?? false
            Instantiator {
                model: [].filter.call(bar.sortAction?.children ?? [], action => action.visible && !action.separator)
                delegate: Choice {
                    required property var modelData
                    text: modelData.text
                    enabled: modelData.enabled
                    on: modelData.checked
                    onChosen: modelData.trigger()
                }
                onObjectAdded: (index, object) => sortMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => sortMenu.removeItem(object)
            }
        }
        QQC2.Action {
            text: qsTr("Choose Columns…")
            enabled: bar.viewAction?.mode === "details"
            onTriggered: bar.viewAction.columnsRequested()
        }
        QQC2.MenuSeparator {}
        QQC2.Action {
            text: qsTr("Refresh")
            icon.name: "view-refresh"
            shortcut: "F5"
            enabled: Player.authorized && Boolean(bar.page?.refresh)
            onTriggered: {
                Api.refresh();
                bar.page.refresh();
            }
        }
        QQC2.MenuSeparator {}
        Choice {
            action: QQC2.Action {
                text: qsTr("Show Menu Bar")
                shortcut: "Ctrl+M"
                onTriggered: bar.toggle()
            }
            on: bar.shown
        }
    }

    QQC2.Menu {
        title: qsTr("&Go")
        QQC2.Action {
            text: qsTr("Back")
            icon.name: "go-previous"
            enabled: bar.window.pageStack.currentIndex > 0
            onTriggered: bar.window.pageStack.goBack()
        }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { action: bar.window.homeAction }
        QQC2.MenuItem { action: bar.window.searchAction }
        QQC2.MenuItem { action: bar.window.chartsAction }
        QQC2.MenuItem { action: bar.window.radioAction }
        QQC2.Action {
            text: qsTr("Search in This List")
            icon.name: "search"
            enabled: bar.page?.header?.searchBar?.visible ?? false
            onTriggered: bar.page.header.searchBar.field.forceActiveFocus()
        }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { action: bar.window.recentAction }
        QQC2.MenuItem { action: bar.window.artistsAction }
        QQC2.MenuItem { action: bar.window.albumsAction }
        QQC2.MenuItem { action: bar.window.playlistsAction }
        QQC2.MenuItem { action: bar.window.songsAction }
        QQC2.MenuItem { action: bar.window.historyAction }
    }

    QQC2.Menu {
        title: qsTr("&Playback")
        QQC2.Action {
            text: Player.playing ? qsTr("Pause") : qsTr("Play")
            icon.name: Player.playing ? "media-playback-pause" : "media-playback-start"
            shortcut: "Ctrl+Space"
            enabled: bar.playing
            onTriggered: Player.playPause()
        }
        QQC2.Action {
            text: qsTr("Previous")
            icon.name: "media-skip-backward"
            shortcut: "Ctrl+Left"
            enabled: bar.playing && !Player.live
            onTriggered: Player.command("previous", {})
        }
        QQC2.Action {
            text: qsTr("Next")
            icon.name: "media-skip-forward"
            shortcut: "Ctrl+Right"
            enabled: bar.playing && !Player.live
            onTriggered: Player.command("next", {})
        }
        QQC2.MenuSeparator {}
        Choice {
            text: qsTr("Shuffle")
            enabled: Player.authorized && Queue.editable
            on: Player.shuffle
            onChosen: Player.command("shuffle", { on: !Player.shuffle })
        }
        QQC2.Menu {
            title: qsTr("Repeat")
            enabled: Player.authorized && Queue.editable
            Repeat { mode: 0; text: qsTr("Off") }
            Repeat { mode: 2; text: qsTr("All Songs") }
            Repeat { mode: 1; text: qsTr("This Song") }
        }
        Choice {
            text: qsTr("Gapless Playback")
            enabled: Player.ready
            on: bar.gapless
            onChosen: bar.toggleGapless()
        }
        QQC2.MenuSeparator {}
        QQC2.Action {
            text: qsTr("Volume Up")
            icon.name: "audio-volume-high"
            shortcut: "Ctrl+Up"
            enabled: Player.ready
            onTriggered: bar.changeVolume(0.05)
        }
        QQC2.Action {
            text: qsTr("Volume Down")
            icon.name: "audio-volume-low"
            shortcut: "Ctrl+Down"
            enabled: Player.ready
            onTriggered: bar.changeVolume(-0.05)
        }
        QQC2.MenuSeparator {}
        QQC2.Action {
            text: qsTr("Next Songs")
            icon.name: "view-media-playlist"
            enabled: bar.playing
            onTriggered: bar.window.toggleQueue()
        }
        QQC2.Action {
            text: qsTr("Mini Player")
            icon.name: "window-minimize-pip"
            shortcut: "Ctrl+Shift+M"
            enabled: bar.playing
            onTriggered: bar.window.openMiniPlayer()
        }
    }

    // About the song that is playing.
    QQC2.Menu {
        title: qsTr("&Song")
        QQC2.Action {
            text: qsTr("Add to Playlist…")
            icon.name: "view-media-playlist"
            enabled: bar.playing && Player.authorized && !Player.live
            onTriggered: bar.window.editPlaylists(bar.song)
        }
        QQC2.Action {
            text: qsTr("Add to Library")
            icon.name: "list-add"
            enabled: bar.playing && Player.authorized && !Player.live && bar.song.type === "songs"
            onTriggered: bar.window.addToLibrary(bar.song)
        }
        QQC2.MenuSeparator {}
        QQC2.Action {
            text: qsTr("Go to Artist")
            icon.name: "view-media-artist"
            enabled: bar.playing && !Player.live
            onTriggered: bar.window.openRelated(bar.song, "artists")
        }
        QQC2.Action {
            text: qsTr("Go to Album")
            icon.name: "media-album-cover"
            enabled: bar.playing && !Player.live
            onTriggered: bar.window.openRelated(bar.song, "albums")
        }
        QQC2.Action {
            text: qsTr("Go to Where It Plays From")
            icon.name: "go-jump"
            enabled: bar.playing
            onTriggered: bar.window.footer.openSource()
        }
    }

    QQC2.Menu {
        title: qsTr("&Help")
        QQC2.Action {
            text: qsTr("About Kadenza")
            icon.name: "help-about"
            onTriggered: about.open()
        }
    }

    Kirigami.PromptDialog {
        id: about
        parent: bar.window.QQC2.Overlay.overlay
        title: qsTr("Kadenza %1").arg(bar.window.version)
        subtitle: qsTr("An Apple Music player for KDE. It is not made or endorsed by Apple.")
        standardButtons: Kirigami.Dialog.Close
    }
}
