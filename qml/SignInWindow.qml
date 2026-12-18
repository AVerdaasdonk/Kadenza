import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtWebEngine
import org.kde.kirigami as Kirigami

// Apple's own sign-in page. The address is shown so people can see who gets their password.
Kirigami.AbstractApplicationWindow {
    id: root

    required property WebEngineProfile profile

    function accept(request) {
        request.openIn(view);
    }

    title: qsTr("Sign in to Apple Music")
    width: Kirigami.Units.gridUnit * 34
    height: Kirigami.Units.gridUnit * 40
    modality: Qt.WindowModal
    onClosing: destroy()

    header: QQC2.ToolBar {
        contentItem: RowLayout {
            Kirigami.Icon {
                readonly property bool secure: view.url.toString().startsWith("https://")
                source: secure ? "lock" : "unlock"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }
            QQC2.Label {
                text: view.url.toString().split("/")[2] ?? ""
                elide: Text.ElideMiddle
                Layout.fillWidth: true
            }
            QQC2.BusyIndicator {
                visible: view.loading
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            }
        }
    }

    WebEngineView {
        id: view
        anchors.fill: parent
        profile: root.profile
        // QtWebEngine offers passkeys, but PublicKeyCredential.getClientCapabilities() never
        // answers. Apple's form waits for it and gets stuck after the email address, so hide
        // passkeys: Apple then asks for the password instead.
        Component.onCompleted: userScripts.collection = [{
            name: "no-passkeys",
            sourceCode: "delete window.PublicKeyCredential;",
            injectionPoint: WebEngineScript.DocumentCreation,
            worldId: WebEngineScript.MainWorld,
            runsOnSubFrames: true
        }]
        onJavaScriptConsoleMessage: (level, message, line, source) => {
            if (level === WebEngineView.ErrorMessageLevel) {
                console.warn("sign-in page:", message);
            }
        }
        onWindowCloseRequested: root.close()
        onNewWindowRequested: request => Qt.openUrlExternally(request.requestedUrl)
    }
}
