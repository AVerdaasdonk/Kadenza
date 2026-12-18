//! The few Qt and KDE calls that cxx-qt-lib doesn't wrap.

use cxx_qt::casting::Upcast;
use cxx_qt_lib::QQmlApplicationEngine;
use std::pin::Pin;

#[cxx::bridge]
mod ffi {
    #[namespace = "QtWebEngineQuick"]
    unsafe extern "C++" {
        include!("QtWebEngineQuick/qtwebenginequickglobal.h");
        fn initialize();
    }

    unsafe extern "C++" {
        include!("cxx-qt-lib/qqmlengine.h");
        type QQmlEngine = cxx_qt_lib::QQmlEngine;
    }

    unsafe extern "C++" {
        include!("imagecache.h");
        #[cxx_name = "cacheImages"]
        fn cache_images(engine: Pin<&mut QQmlEngine>);

        include!("application.h");
        #[cxx_name = "keepRunningWithoutWindows"]
        fn keep_running_without_windows();
    }

    #[namespace = "KLocalization"]
    unsafe extern "C++" {
        include!("klocalizedqmlcontext.h");
        #[namespace = ""]
        type KLocalizedQmlContext;
        #[cxx_name = "setupLocalizedContext"]
        unsafe fn setup_localized_context(engine: *mut QQmlEngine) -> *mut KLocalizedQmlContext;
    }
}

/// Must run before the application object is created.
pub fn initialize() {
    ffi::initialize();
}

/// Provides the i18n functions that KDE's own QML components call.
pub fn set_up_translations(engine: Pin<&mut QQmlApplicationEngine>) {
    let engine: Pin<&mut ffi::QQmlEngine> = engine.upcast_pin();
    // SAFETY: the pointer is valid, and the engine takes ownership of the context.
    unsafe { ffi::setup_localized_context(engine.get_unchecked_mut()) };
}

/// Leaves quitting to Main.qml, so that the music can go on without a window.
pub fn keep_running_without_windows() {
    ffi::keep_running_without_windows();
}

/// Keeps the covers that QML loads on disk. Call before loading any QML.
pub fn cache_images(engine: Pin<&mut QQmlApplicationEngine>) {
    ffi::cache_images(engine.upcast_pin());
}

/// Adds our flags to whatever the user already set.
///
/// # Safety
/// Changes the environment, so no other thread may be running yet.
pub unsafe fn set_chromium_flags(widevine: Option<&std::path::Path>) {
    const VARIABLE: &str = "QTWEBENGINE_CHROMIUM_FLAGS";
    let mut flags = std::env::var(VARIABLE).unwrap_or_default();
    // Playback starts from native buttons, so the page never sees a gesture. It is
    // never shown either, hence no throttling. We provide our own MPRIS service.
    flags += " --autoplay-policy=no-user-gesture-required \
              --disable-background-timer-throttling \
              --disable-renderer-backgrounding \
              --disable-features=HardwareMediaKeyHandling,MediaSessionService";
    if let Some(path) = widevine {
        flags += &format!(" --widevine-path=\"{}\"", path.display());
    }
    unsafe { std::env::set_var(VARIABLE, flags) };
}
