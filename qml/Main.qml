import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

Kirigami.ApplicationWindow {
    id: root

    required property bool widevineFound
    required property url playerUrl
    required property string version
    property string section: ""

    title: (Player.trackId ? [Player.title, Player.artist] : []).concat(qsTr("Kadenza")).filter(Boolean).join(" - ")
    width: Kirigami.Units.gridUnit * 60
    height: Kirigami.Units.gridUnit * 40
    minimumWidth: Kirigami.Units.gridUnit * 20
    minimumHeight: Kirigami.Units.gridUnit * 20

    function open(name, page, properties) {
        section = name;
        pageStack.clear();
        pageStack.push(Qt.resolvedUrl(page), properties ?? {});
    }

    function openLibrary(name, title, path) {
        open(name, "GridPage.qml", { title: title, path: path });
    }

    // Shows the queue on top of the current page, or goes back from it.
    function toggleQueue() {
        const page = pageStack.currentItem;
        if (!(page instanceof QueuePage)) {
            pageStack.push(Qt.resolvedUrl("QueuePage.qml"), {});
        } else if (page.showHistory) {
            page.showHistory = false;
        } else if (pageStack.depth > 1) {
            pageStack.pop();
        } else {
            openHome();
        }
    }

    function openItem(item) {
        if (item.type === "stations") {
            Player.command("playStation", { id: item.itemId });
        } else if (item.type.endsWith("artists")) {
            pageStack.push(Qt.resolvedUrl("ArtistPage.qml"), { title: item.name, path: item.href });
        } else {
            pageStack.push(Qt.resolvedUrl("TracksPage.qml"), { title: item.name, path: item.href + "/tracks" });
        }
    }

    // Opens a page on top of the current one, unless that is already the same page.
    function openOnTop(page, properties) {
        if (pageStack.currentItem?.path !== properties.path) {
            pageStack.push(Qt.resolvedUrl(page), properties);
        }
    }

    // Opens the album or artist ("albums" or "artists") of a song, or the artist of an album.
    function openRelated(item, kind) {
        const songs = item.itemId.startsWith("i.") ? "/v1/me/library/songs/" : "/v1/catalog/{{storefrontId}}/songs/";
        const path = item.type.endsWith("albums") ? item.href : songs + item.itemId;
        const album = kind === "albums";
        const name = album ? item.album : item.subtitle;
        Api.get(path, { include: kind }, (data, error) => {
            const target = data.data?.[0]?.relationships?.[kind]?.data?.[0];
            if (error || !target?.href) {
                Player.failed(error || qsTr("Apple Music has no page for “%1”.").arg(name));
                return;
            }
            openOnTop(album ? "TracksPage.qml" : "ArtistPage.qml", {
                title: target.attributes?.name ?? name,
                path: target.href + (album ? "/tracks" : "")
            });
        });
    }

    // Adds a song or album to a playlist, or only creates a playlist when there is none.
    function editPlaylists(song) {
        const dialog = playlistDialog.createObject(root, { song: song });
        dialog.open();
        return dialog;
    }

    function showSongMenu(song, item, x, y) {
        songMenu.song = song;
        songMenu.popup(item, x, y);
    }

    function playNext(item) {
        enqueue(item, "playNext", qsTr("“%1” plays next.").arg(item.name));
    }

    function addToQueue(item) {
        enqueue(item, "addToQueue", qsTr("Added “%1” to the queue.").arg(item.name));
    }

    function enqueue(item, request, message) {
        Api[request](item, (data, error) => {
            if (error || !data.count) {
                Player.failed(error || qsTr("There are no playable songs in “%1”.").arg(item.name));
            } else if (!data.started) {
                showPassiveNotification(item.type.endsWith("songs") ? message
                    : message + " " + qsTr("%n song(s)", "", data.count));
            }
        });
    }

    // A song, album or playlist of the catalogue.
    function addToLibrary(song) {
        Api.post("/v1/me/library?ids%5B" + song.type + "%5D=" + encodeURIComponent(song.itemId), null, (data, error) => {
            showPassiveNotification(error || qsTr("Added “%1” to your library.").arg(song.name), error ? "long" : "short");
        });
    }

    property MiniPlayer miniPlayer: null
    property int fullVisibility: Window.Windowed // maximised or not

    function openMiniPlayer() {
        if (miniPlayer || !Player.trackId) {
            return;
        }
        miniPlayer = miniPlayerWindow.createObject(root);
        miniPlayer.show();
        putAway();
    }

    function closeMiniPlayer() {
        if (!miniPlayer) {
            return;
        }
        const window = miniPlayer;
        miniPlayer = null;
        bringBack();
        window.destroy();
    }

    function putAway() {
        if (visible) {
            fullVisibility = visibility;
            hide();
        }
    }

    function bringBack() {
        if (miniPlayer) {
            closeMiniPlayer();
            return;
        }
        if (visible) {
            raise();
        } else if (fullVisibility === Window.Maximized) {
            showMaximized();
        } else if (fullVisibility === Window.FullScreen) {
            showFullScreen();
        } else {
            show();
        }
        requestActivate();
    }

    // Closing the window leaves the music playing, as long as the tray icon can bring it back.
    property bool keepRunning: String(ViewSettings.value("background", true)) !== "false"
    property var tray: null

    function toggleKeepRunning() {
        keepRunning = !keepRunning;
        ViewSettings.setValue("background", keepRunning);
    }

    function toggleWindow() {
        if (visible && active) {
            putAway();
        } else {
            bringBack();
        }
    }

    onClosing: close => {
        if (keepRunning && tray?.available) {
            close.accepted = false;
            putAway();
            tray.explain();
        } else {
            Qt.quit();
        }
    }

    function openHome() {
        if (Player.authorized) {
            open("home", "HomePage.qml");
        } else {
            open("settings", "SettingsPage.qml");
        }
    }

    // The menu bar has the sidebar's actions too.
    readonly property alias homeAction: homeAction
    readonly property alias searchAction: searchAction
    readonly property alias chartsAction: chartsAction
    readonly property alias radioAction: radioAction
    readonly property alias recentAction: recentAction
    readonly property alias artistsAction: artistsAction
    readonly property alias albumsAction: albumsAction
    readonly property alias playlistsAction: playlistsAction
    readonly property alias songsAction: songsAction
    readonly property alias historyAction: historyAction
    readonly property alias accountAction: accountAction

    menuBar: AppMenuBar { window: root }

    Shortcut {
        sequence: "F10" // as in other KDE applications
        enabled: !root.menuBar.shown
        onActivated: root.menuBar.openButtonMenu(menuButton)
    }

    pageStack.globalToolBar.style: Kirigami.ApplicationHeaderStyle.ToolBar
    pageStack.columnView.columnResizeMode: Kirigami.ColumnView.SingleColumn

    globalDrawer: Kirigami.GlobalDrawer {
        modal: !root.wideScreen
        width: Kirigami.Units.gridUnit * 12
        // Wrapped, because the drawer interrupts the line at its side for a header that it recognises.
        header: Item {
            visible: !root.menuBar.shown
            implicitHeight: sidebarHeader.height
            Kirigami.AbstractApplicationHeader {
                id: sidebarHeader
                width: parent.width
                contentItem: RowLayout {
                    anchors {
                        left: parent?.left
                        right: parent?.right
                        rightMargin: Kirigami.Units.smallSpacing
                    }
                    Kirigami.Heading {
                        text: qsTr("Kadenza")
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                    }
                    QQC2.ToolButton {
                        id: menuButton
                        text: qsTr("Open Menu")
                        icon.name: "application-menu"
                        display: QQC2.AbstractButton.IconOnly
                        down: pressed || root.menuBar.buttonMenu.opened
                        onClicked: root.menuBar.openButtonMenu(menuButton)
                        QQC2.ToolTip.text: text
                        QQC2.ToolTip.visible: hovered && !root.menuBar.buttonMenu.opened
                        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }
                }
            }
        }
        actions: [
            Kirigami.Action {
                id: homeAction
                text: qsTr("Home")
                icon.name: "go-home"
                enabled: Player.authorized
                checked: root.section === "home"
                onTriggered: root.openHome()
            },
            Kirigami.Action {
                id: searchAction
                text: qsTr("Search")
                icon.name: "search"
                shortcut: StandardKey.Find
                enabled: Player.ready
                checked: root.section === "search"
                onTriggered: root.open("search", "SearchPage.qml")
            },
            Kirigami.Action {
                id: chartsAction
                text: qsTr("Charts")
                icon.name: "view-statistics"
                enabled: Player.authorized
                checked: root.section === "charts"
                onTriggered: root.open("charts", "ChartsPage.qml")
            },
            Kirigami.Action {
                id: radioAction
                text: qsTr("Radio")
                icon.name: "radio"
                enabled: Player.authorized
                checked: root.section === "radio"
                onTriggered: root.open("radio", "RadioPage.qml")
            },
            Kirigami.Action {
                id: recentAction
                text: qsTr("Recently Added")
                icon.name: "document-open-recent"
                enabled: Player.authorized
                checked: root.section === "recent"
                onTriggered: root.openLibrary("recent", text, "/v1/me/library/recently-added")
            },
            Kirigami.Action {
                id: artistsAction
                text: qsTr("Artists")
                icon.name: "view-media-artist"
                enabled: Player.authorized
                checked: root.section === "artists"
                onTriggered: root.openLibrary("artists", text, "/v1/me/library/artists")
            },
            Kirigami.Action {
                id: albumsAction
                text: qsTr("Albums")
                icon.name: "media-album-cover"
                enabled: Player.authorized
                checked: root.section === "albums"
                onTriggered: root.openLibrary("albums", text, "/v1/me/library/albums")
            },
            Kirigami.Action {
                id: playlistsAction
                text: qsTr("Playlists")
                icon.name: "view-media-playlist"
                enabled: Player.authorized
                checked: root.section === "playlists"
                onTriggered: root.openLibrary("playlists", text, "/v1/me/library/playlists")
            },
            Kirigami.Action {
                id: songsAction
                text: qsTr("Songs")
                icon.name: "view-media-track"
                enabled: Player.authorized
                checked: root.section === "songs"
                onTriggered: root.open("songs", "TracksPage.qml", { title: text, path: "/v1/me/library/songs" })
            },
            Kirigami.Action {
                id: historyAction
                text: qsTr("History")
                icon.name: "view-history"
                enabled: Player.authorized
                checked: root.section === "history"
                onTriggered: root.open("history", "QueuePage.qml", { showHistory: true })
            },
            Kirigami.Action {
                id: accountAction
                text: qsTr("Account")
                icon.name: "configure"
                checked: root.section === "settings"
                onTriggered: root.open("settings", "SettingsPage.qml")
            }
        ]
    }

    pageStack.initialPage: Qt.resolvedUrl("SettingsPage.qml")
    Component.onCompleted: {
        section = "settings";
        Credentials.load();
        const component = Qt.createComponent("TrayIcon.qml"); // its module may not be installed
        if (component.status === Component.Ready) {
            tray = component.createObject(root, { window: root });
        } else {
            console.warn("No tray icon:", component.errorString());
        }
    }

    header: Kirigami.InlineMessage {
        visible: !root.widevineFound
        position: Kirigami.InlineMessage.Position.Header
        type: Kirigami.MessageType.Warning
        text: qsTr("Widevine was not found, so songs cannot play in full. Install Google Chrome, or play any protected video in Firefox once, then restart Kadenza.")
    }

    footer: PlayerBar {
        id: playerBar
        visible: Player.trackId.length > 0
        queueOpen: root.pageStack.currentItem instanceof QueuePage && !root.pageStack.currentItem.showHistory
        onQueueRequested: root.toggleQueue()
        onMiniPlayerRequested: root.openMiniPlayer()
        onSongMenuRequested: (song, button) => root.showSongMenu(song, button, 0, 0)
        onPageRequested: (page, properties) => root.openOnTop(page, properties)
        // The window moves the footer left by the width of the drawer; undo that.
        transform: Translate { x: -playerBar.x }
        height: visible ? implicitHeight : 0 // the drawer reserves room for it
    }

    Connections {
        target: Player
        function onAuthorizedChanged() {
            root.openHome();
        }
        function onFailed(message) {
            root.showPassiveNotification(message, "long");
        }
        function onRaiseRequested() {
            root.bringBack();
        }
        function onQuitRequested() {
            Qt.quit();
        }
    }

    WebPlayer {
        id: webPlayer
        pageUrl: root.playerUrl
        version: root.version
        onSignInRequested: request => {
            const window = signInWindow.createObject(root, { profile: webPlayer.profile, transientParent: root });
            window.accept(request);
            window.show();
        }
    }

    Component {
        id: miniPlayerWindow
        MiniPlayer {
            onRestoreRequested: root.closeMiniPlayer()
        }
    }

    Component {
        id: signInWindow
        SignInWindow {}
    }

    SongMenu {
        id: songMenu
        onPlayNextRequested: item => root.playNext(item)
        onQueueRequested: item => root.addToQueue(item)
        onPlaylistRequested: song => root.editPlaylists(song)
        onLibraryRequested: song => root.addToLibrary(song)
    }

    Component {
        id: playlistDialog
        PlaylistDialog {
            onDone: message => root.showPassiveNotification(message)
            onClosed: destroy()
        }
    }
}
