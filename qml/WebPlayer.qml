import QtQuick
import QtWebChannel
import QtWebEngine
import org.kadenza.app

// Runs MusicKit JS. Never shown; it only produces sound.
WebEngineView {
    id: view

    required property url pageUrl
    required property string version
    property bool loaded: false
    property bool configured: false

    signal signInRequested(var request)

    // MusicKit accepts one token per page, so a different key needs a fresh page.
    function configure() {
        if (configured) {
            loaded = configured = false;
            reload();
        } else if (loaded && Credentials.token) {
            configured = true;
            bridge.command("configure", {
                developerToken: Credentials.token, version: version,
                gapless: String(ViewSettings.value("gapless", true)) !== "false"
            });
        }
    }

    visible: false
    webChannel: WebChannel { registeredObjects: [bridge] }

    readonly property WebEngineProfilePrototype profilePrototype: WebEngineProfilePrototype {
        storageName: "kadenza"
        persistentCookiesPolicy: WebEngineProfile.ForcePersistentCookies
    }

    // The only object Apple's script can reach.
    QtObject {
        id: bridge
        WebChannel.id: "bridge"

        signal command(string name, var args)

        function event(name: string, payload: var) {
            if (name === "loaded") {
                view.loaded = true;
                view.configured = false;
                Api.reset();
                Player.reset();
                Queue.reset();
                view.configure();
            } else if (name === "response") {
                Api.respond(payload);
            } else if (name === "queue") {
                Queue.update(payload);
            } else {
                Player.handle(name, payload);
            }
        }
    }

    Connections {
        target: Player
        function onCommand(name, args) {
            bridge.command(name, args);
        }
    }
    Connections {
        target: Credentials
        function onTokenChanged() {
            view.configure();
        }
    }

    Component.onCompleted: {
        // Not in a binding: the prototype has no instance until it is complete, and the view
        // would silently keep a temporary profile that forgets the sign-in.
        profile = profilePrototype.instance();
        userScripts.collection = [{
            name: "qwebchannel",
            sourceUrl: "qrc:///qtwebchannel/qwebchannel.js",
            injectionPoint: WebEngineScript.DocumentCreation,
            worldId: WebEngineScript.MainWorld
        }];
        url = pageUrl;
    }

    // The bridge must only ever be reachable from our own page.
    onNavigationRequested: request => {
        if (request.isMainFrame && !request.url.toString().startsWith(pageUrl.toString())) {
            request.reject();
        }
    }
    onNewWindowRequested: request => signInRequested(request)
    onRenderProcessTerminated: reload()
    onJavaScriptConsoleMessage: (level, message, line, source) => {
        if (level === WebEngineView.ErrorMessageLevel) {
            console.warn("web player:", message);
        }
    }
}
