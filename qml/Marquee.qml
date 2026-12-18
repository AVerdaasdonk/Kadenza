import QtQuick
import org.kde.kirigami as Kirigami

// Shows its content on one line. What does not fit scrolls to its end and back, except while it is
// pointed at, so that links in it can be clicked.
Item {
    id: root

    default property alias content: line.data
    readonly property real overflow: Math.max(0, Math.ceil(line.implicitWidth - width))
    readonly property real offset: -line.x
    readonly property bool scrolls: overflow > 0 && visible && Kirigami.Units.longDuration > 0 // 0: no animations

    implicitWidth: Math.ceil(line.implicitWidth)
    implicitHeight: line.implicitHeight
    clip: overflow > 0

    function restart() {
        scrolling.stop();
        line.x = 0;
        if (scrolls) {
            scrolling.start();
            if (pointer.hovered) {
                scrolling.pause();
            }
        }
    }

    onOverflowChanged: restart()
    onScrollsChanged: restart()

    HoverHandler {
        id: pointer
        onHoveredChanged: {
            if (scrolling.running) {
                hovered ? scrolling.pause() : scrolling.resume();
            }
        }
    }

    Row {
        id: line
        spacing: Kirigami.Units.smallSpacing
    }

    SequentialAnimation {
        id: scrolling

        readonly property int duration: root.overflow * 35 // ms

        loops: Animation.Infinite
        PauseAnimation { duration: 3000 }
        NumberAnimation { target: line; property: "x"; to: -root.overflow; duration: scrolling.duration }
        PauseAnimation { duration: 2000 }
        NumberAnimation { target: line; property: "x"; to: 0; duration: scrolling.duration }
    }
}
