import QtQuick
import QtQuick.Controls as QQC2
import org.kadenza.app

// Searches one of the main lists of the library; hidden for other lists.
QQC2.ToolBar {
    id: bar

    required property PagedList list
    property alias placeholderText: field.placeholderText
    property alias field: field

    visible: list.searchType
    height: visible ? implicitHeight : 0

    contentItem: DelayedSearchField {
        id: field
        focusSequences: ["Ctrl+Shift+F"]
        onSearched: term => bar.list.search(term)
    }
}
