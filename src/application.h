#pragma once

#include <QGuiApplication>

// For playing on with the window closed: Main.qml decides when to quit.
inline void keepRunningWithoutWindows()
{
    QGuiApplication::setQuitOnLastWindowClosed(false);
}
