import QtQuick
import org.kde.kirigami as Kirigami
import org.kadenza.app

// Chooses how a page shows its items.
Kirigami.Action {
    id: root

    required property string settingsKey
    property bool hasGrid: true
    property bool hasDetails: true
    property string mode: hasGrid ? "grid" : "list"

    signal columnsRequested

    function choose(name: string) {
        mode = name;
        ViewSettings.setValue(settingsKey, name);
    }

    component Choice: Kirigami.Action {
        required property string name
        checkable: true
        checked: root.mode === name
        onTriggered: {
            root.choose(name);
            checked = Qt.binding(() => root.mode === name); // a click replaces the binding
        }
    }

    text: qsTr("View")
    icon.name: mode === "grid" ? "view-list-icons" : mode === "list" ? "view-list-text" : "view-list-details"

    Component.onCompleted: {
        const saved = ViewSettings.value(settingsKey, mode);
        if (saved === "list" || (saved === "grid" && hasGrid) || (saved === "details" && hasDetails)) {
            mode = saved;
        }
    }

    Choice {
        name: "grid"
        visible: root.hasGrid
        text: qsTr("Grid")
        icon.name: "view-list-icons"
    }
    Choice {
        name: "list"
        text: qsTr("List")
        icon.name: "view-list-text"
    }
    Choice {
        name: "details"
        visible: root.hasDetails
        text: qsTr("Details")
        icon.name: "view-list-details"
    }
    Kirigami.Action {
        visible: root.mode === "details"
        separator: true
    }
    Kirigami.Action {
        visible: root.mode === "details"
        text: qsTr("Choose Columns…")
        onTriggered: root.columnsRequested()
    }
}
