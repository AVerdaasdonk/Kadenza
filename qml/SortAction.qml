import QtQuick
import org.kde.kirigami as Kirigami
import org.kadenza.app

// Chooses the order of a PagedList.
Kirigami.Action {
    id: root

    required property PagedList list
    property var roles: [] // the orders that make sense for this list

    component Choice: Kirigami.Action {
        required property string role
        visible: !role || root.roles.includes(role)
        checkable: true
        checked: root.list.sortRole === role
        onTriggered: {
            root.list.sortBy(role, root.list.newestFirst.includes(role));
            checked = Qt.binding(() => root.list.sortRole === role); // a click replaces the binding
        }
    }

    visible: list.sortable
    text: qsTr("Sort")
    icon.name: "view-sort"

    Choice { role: ""; text: qsTr("Default Order") }
    Choice { role: "name"; text: qsTr("Name") }
    Choice { role: "subtitle"; text: qsTr("Artist") }
    Choice { role: "album"; text: qsTr("Album") }
    Choice { role: "year"; text: qsTr("Release Date") }
    Choice { role: "duration"; text: qsTr("Length") }
    Choice { role: "trackCount"; text: qsTr("Number of Songs") }
    Choice { role: "added"; text: qsTr("Date Added") }
    Choice { role: "modified"; text: qsTr("Date Changed") }
    Kirigami.Action { separator: true }
    Kirigami.Action {
        text: qsTr("Descending")
        enabled: root.list.sortRole
        checkable: true
        checked: root.list.descending
        onTriggered: {
            root.list.sortBy(root.list.sortRole, !root.list.descending);
            checked = Qt.binding(() => root.list.descending);
        }
    }
}
