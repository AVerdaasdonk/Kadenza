import QtQuick
import org.kde.kirigami as Kirigami

// Searches when the typing pauses, or right away on Enter.
Kirigami.SearchField {
    id: field

    signal searched(string term)

    autoAccept: false
    focusSequences: [] // Ctrl+F already opens the search in Apple Music
    onTextChanged: debounce.restart()
    onAccepted: debounce.triggered()

    Timer {
        id: debounce
        interval: 350
        onTriggered: {
            stop();
            field.searched(field.text.trim());
        }
    }
}
