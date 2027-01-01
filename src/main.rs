mod credentials;
mod kwin;
mod mpris;
mod player;
mod qt;
mod token;
mod webhost;
mod widevine;

use cxx_qt_lib::{
    QGuiApplication, QMap, QMapPair_QString_QVariant, QQmlApplicationEngine, QQuickStyle, QString,
    QUrl, QVariant,
};
use cxx_qt_lib_extras::QApplication;
use std::process::ExitCode;

pub const APP_ID: &str = "software.dutch.Kadenza";

fn main() -> ExitCode {
    let widevine = widevine::find();
    // SAFETY: nothing has started a thread yet.
    unsafe { qt::set_chromium_flags(widevine.as_deref()) };

    if let Err(error) = webhost::start() {
        // The usual reason is that we are already running.
        if mpris::raise_running_instance().is_ok() {
            return ExitCode::SUCCESS;
        }
        eprintln!("Kadenza could not open its local port: {error}");
        return ExitCode::FAILURE;
    }

    qt::initialize();
    let mut app = QApplication::new();
    app.pin_mut()
        .set_application_name(&QString::from("kadenza"));
    app.pin_mut()
        .set_application_version(&QString::from(env!("CARGO_PKG_VERSION")));
    QGuiApplication::set_desktop_file_name(&QString::from(APP_ID));
    if std::env::var_os("QT_QUICK_CONTROLS_STYLE").is_none() {
        QQuickStyle::set_style(&QString::from("org.kde.desktop"));
    }

    qt::keep_running_without_windows();

    let mut properties = QMap::<QMapPair_QString_QVariant>::default();
    properties.insert(
        QString::from("widevineFound"),
        QVariant::from(&widevine.is_some()),
    );
    properties.insert(
        QString::from("playerUrl"),
        QVariant::from(&QUrl::from(webhost::URL)),
    );
    properties.insert(
        QString::from("version"),
        QVariant::from(&QString::from(env!("CARGO_PKG_VERSION"))),
    );

    let mut engine = QQmlApplicationEngine::new();
    qt::set_up_translations(engine.pin_mut());
    qt::cache_images(engine.pin_mut());
    engine.pin_mut().set_initial_properties(&properties);
    engine
        .pin_mut()
        .load(&QUrl::from("qrc:/qt/qml/org/kadenza/app/qml/Main.qml"));
    ExitCode::from(u8::try_from(app.pin_mut().exec()).unwrap_or(1))
}
