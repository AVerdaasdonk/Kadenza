pragma Singleton

import QtCore

// Remembers how each kind of page shows its items: "grid", "list" or "details".
Settings {
    location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/kadenzarc"
    category: "View"
}
