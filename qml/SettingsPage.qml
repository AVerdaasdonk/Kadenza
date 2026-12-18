import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard
import org.kadenza.app

FormCard.FormCardPage {
    id: page

    property url keyFile
    readonly property bool configured: Credentials.token.length > 0

    title: qsTr("Account")

    FormCard.FormHeader {
        title: qsTr("Apple Music")
        visible: page.configured
    }
    FormCard.FormCard {
        visible: page.configured
        FormCard.FormTextDelegate {
            text: Player.authorized ? qsTr("Signed in") : qsTr("Not signed in")
            description: Player.connectionError ? qsTr("Apple Music refused the connection: %1").arg(Player.connectionError)
                : !Player.ready ? qsTr("Connecting to Apple Music…")
                : Player.authorized ? qsTr("Your library and full songs are available.")
                : qsTr("You sign in on Apple's own page. Kadenza never sees your password.")
        }
        FormCard.FormDelegateSeparator {}
        FormCard.FormButtonDelegate {
            text: Player.authorized ? qsTr("Sign out") : qsTr("Sign in with Apple…")
            icon.name: Player.authorized ? "system-log-out" : "im-user"
            enabled: Player.ready
            onClicked: Player.authorized ? Player.command("signOut", {}) : Player.command("signIn", {})
        }
    }

    FormCard.FormHeader { title: qsTr("MusicKit key") }
    FormCard.FormCard {
        visible: page.configured
        FormCard.FormTextDelegate {
            text: qsTr("Key %1").arg(Credentials.keyId)
            description: qsTr("Team %1. Stored in KWallet.").arg(Credentials.teamId)
        }
        FormCard.FormDelegateSeparator {}
        FormCard.FormButtonDelegate {
            text: qsTr("Remove key")
            icon.name: "edit-delete"
            enabled: !Credentials.busy
            onClicked: Credentials.clear()
        }
    }
    FormCard.FormCard {
        visible: !page.configured
        FormCard.FormTextDelegate {
            text: qsTr("Connect your Apple Developer account")
            description: qsTr("Create a key with Media Services enabled, download the .p8 file, and choose it here.")
        }
        FormCard.FormButtonDelegate {
            text: qsTr("Open Apple's key page")
            icon.name: "internet-services"
            onClicked: Qt.openUrlExternally("https://developer.apple.com/account/resources/authkeys/list")
        }
        FormCard.FormDelegateSeparator {}
        FormCard.FormButtonDelegate {
            text: page.keyFile.toString() ? page.keyFile.toString().split("/").pop() : qsTr("Choose key file…")
            icon.name: "document-open"
            onClicked: fileDialog.open()
        }
        FormCard.FormDelegateSeparator {}
        FormCard.FormTextFieldDelegate {
            id: keyId
            label: qsTr("Key ID")
            maximumLength: 10
        }
        FormCard.FormDelegateSeparator {}
        FormCard.FormTextFieldDelegate {
            id: teamId
            label: qsTr("Team ID (shown under Membership details)")
            maximumLength: 10
        }
        FormCard.FormDelegateSeparator {}
        FormCard.FormButtonDelegate {
            text: qsTr("Save key")
            icon.name: "document-save"
            enabled: !Credentials.busy && page.keyFile.toString().length > 0 && keyId.text.length === 10 && teamId.text.length === 10
            onClicked: Credentials.importKey(page.keyFile, teamId.text.toUpperCase(), keyId.text.toUpperCase())
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        Layout.margins: Kirigami.Units.largeSpacing
        visible: Credentials.error.length > 0
        type: Kirigami.MessageType.Error
        text: Credentials.error
    }

    FileDialog {
        id: fileDialog
        nameFilters: [qsTr("MusicKit keys (*.p8)")]
        onAccepted: {
            page.keyFile = selectedFile;
            keyId.text = Credentials.keyIdFromFile(selectedFile) || keyId.text;
        }
    }
}
