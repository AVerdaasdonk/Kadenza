//! Puts the player on the session bus: media keys, the Plasma media applet, lock
//! screen controls and KDE Connect all go through this.

use crate::player::qobject::Player;
use cxx_qt::CxxQtThread;
use mpris_server::{
    LoopStatus, Metadata, PlaybackRate, PlaybackStatus, PlayerInterface, Property, RootInterface,
    Server, Signal, Time, TrackId, Volume,
    zbus::{self, fdo},
};
use std::pin::Pin;
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use tokio::sync::mpsc::{UnboundedReceiver, UnboundedSender, unbounded_channel};

const NAME: &str = "kadenza";
const MICROS_PER_SECOND: f64 = 1e6;

#[derive(Clone, Debug, Default, PartialEq)]
pub struct State {
    pub track_id: String,
    pub title: String,
    pub artist: String,
    pub album: String,
    pub artwork: String,
    pub duration: f64,
    /// Live radio, which cannot be skipped.
    pub live: bool,
    pub playing: bool,
    pub shuffle: bool,
    /// MusicKit's values: 0 off, 1 one song, 2 everything.
    pub repeat: i32,
    pub volume: f64,
}

#[derive(Default)]
struct Shared {
    state: State,
    position: f64,
}

enum Update {
    Changed(Vec<Property>),
    Seeked(f64),
}

/// The GUI thread's side. The service itself runs on its own thread.
pub struct Mpris {
    shared: Arc<Mutex<Shared>>,
    updates: UnboundedSender<Update>,
}

impl Mpris {
    pub fn start(qt: CxxQtThread<Player>) -> Self {
        let shared = Arc::<Mutex<Shared>>::default();
        let (updates, receiver) = unbounded_channel();
        let service = Service {
            shared: shared.clone(),
            qt,
        };
        std::thread::spawn(move || {
            if let Err(error) = run(service, receiver) {
                eprintln!("Media keys will not work, MPRIS failed: {error}");
            }
        });
        Self { shared, updates }
    }

    pub fn set_state(&self, state: State) {
        let old = std::mem::replace(&mut lock(&self.shared).state, state.clone());
        let changes = state.changes_since(&old);
        if !changes.is_empty() {
            let _ = self.updates.send(Update::Changed(changes));
        }
    }

    pub fn set_position(&self, seconds: f64, seeked: bool) {
        lock(&self.shared).position = seconds;
        if seeked {
            let _ = self.updates.send(Update::Seeked(seconds));
        }
    }
}

/// Brings the window of an already running instance to the front.
pub fn raise_running_instance() -> zbus::Result<()> {
    runtime()?.block_on(async {
        zbus::Connection::session()
            .await?
            .call_method(
                Some(format!("org.mpris.MediaPlayer2.{NAME}")),
                "/org/mpris/MediaPlayer2",
                Some("org.mpris.MediaPlayer2"),
                "Raise",
                &(),
            )
            .await
            .map(drop)
    })
}

fn runtime() -> std::io::Result<tokio::runtime::Runtime> {
    tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()
}

fn run(service: Service, mut updates: UnboundedReceiver<Update>) -> zbus::Result<()> {
    runtime()?.block_on(async {
        let server = Server::new(NAME, service).await?;
        while let Some(update) = updates.recv().await {
            match update {
                Update::Changed(properties) => server.properties_changed(properties).await?,
                Update::Seeked(position) => {
                    server
                        .emit(Signal::Seeked {
                            position: to_time(position),
                        })
                        .await?
                }
            }
        }
        Ok(())
    })
}

fn lock(shared: &Mutex<Shared>) -> MutexGuard<'_, Shared> {
    shared.lock().unwrap_or_else(PoisonError::into_inner)
}

fn to_time(seconds: f64) -> Time {
    Time::from_micros((seconds * MICROS_PER_SECOND) as i64)
}

fn to_seconds(time: Time) -> f64 {
    time.as_micros() as f64 / MICROS_PER_SECOND
}

impl State {
    fn has_track(&self) -> bool {
        !self.track_id.is_empty()
    }

    fn can_skip(&self) -> bool {
        self.has_track() && !self.live
    }

    fn mpris_track_id(&self) -> TrackId {
        if !self.has_track() {
            return TrackId::NO_TRACK;
        }
        // Object paths allow [A-Za-z0-9_] only; ids contain dots and dashes.
        let id: String = self
            .track_id
            .bytes()
            .map(|byte| format!("{byte:02x}"))
            .collect();
        TrackId::try_from(format!("/org/kadenza/track/{id}")).unwrap_or(TrackId::NO_TRACK)
    }

    fn metadata(&self) -> Metadata {
        let metadata = Metadata::builder().trackid(self.mpris_track_id());
        if !self.has_track() {
            return metadata.build();
        }
        metadata
            .length(to_time(self.duration))
            .art_url(&*self.artwork)
            .title(&*self.title)
            .artist([&*self.artist])
            .album(&*self.album)
            .build()
    }

    fn playback_status(&self) -> PlaybackStatus {
        match (self.has_track(), self.playing) {
            (false, _) => PlaybackStatus::Stopped,
            (true, true) => PlaybackStatus::Playing,
            (true, false) => PlaybackStatus::Paused,
        }
    }

    fn loop_status(&self) -> LoopStatus {
        match self.repeat {
            1 => LoopStatus::Track,
            2 => LoopStatus::Playlist,
            _ => LoopStatus::None,
        }
    }

    fn changes_since(&self, old: &State) -> Vec<Property> {
        let mut changes = Vec::new();
        if self.metadata() != old.metadata() {
            changes.push(Property::Metadata(self.metadata()));
        }
        if self.playback_status() != old.playback_status() {
            changes.push(Property::PlaybackStatus(self.playback_status()));
        }
        if self.loop_status() != old.loop_status() {
            changes.push(Property::LoopStatus(self.loop_status()));
        }
        if self.shuffle != old.shuffle {
            changes.push(Property::Shuffle(self.shuffle));
        }
        if self.volume != old.volume {
            changes.push(Property::Volume(self.volume));
        }
        if self.has_track() != old.has_track() {
            let can = self.has_track();
            changes.extend([Property::CanPlay(can), Property::CanPause(can)]);
        }
        if self.can_skip() != old.can_skip() {
            let can = self.can_skip();
            changes.extend([
                Property::CanGoNext(can),
                Property::CanGoPrevious(can),
                Property::CanSeek(can),
            ]);
        }
        changes
    }
}

struct Service {
    shared: Arc<Mutex<Shared>>,
    qt: CxxQtThread<Player>,
}

impl Service {
    fn state(&self) -> State {
        lock(&self.shared).state.clone()
    }

    fn on_player(&self, action: impl FnOnce(Pin<&mut Player>) + Send + 'static) -> fdo::Result<()> {
        self.qt
            .queue(action)
            .map_err(|error| fdo::Error::Failed(error.to_string()))
    }

    fn send(&self, command: &'static str) -> fdo::Result<()> {
        self.on_player(move |player| player.send(command, &[]))
    }
}

impl RootInterface for Service {
    async fn raise(&self) -> fdo::Result<()> {
        self.on_player(|player| player.raise_requested())
    }
    async fn quit(&self) -> fdo::Result<()> {
        self.on_player(|player| player.quit_requested())
    }
    async fn can_quit(&self) -> fdo::Result<bool> {
        Ok(true)
    }
    async fn fullscreen(&self) -> fdo::Result<bool> {
        Ok(false)
    }
    async fn set_fullscreen(&self, _: bool) -> zbus::Result<()> {
        Ok(())
    }
    async fn can_set_fullscreen(&self) -> fdo::Result<bool> {
        Ok(false)
    }
    async fn can_raise(&self) -> fdo::Result<bool> {
        Ok(true)
    }
    async fn has_track_list(&self) -> fdo::Result<bool> {
        Ok(false)
    }
    async fn identity(&self) -> fdo::Result<String> {
        Ok("Kadenza".into())
    }
    async fn desktop_entry(&self) -> fdo::Result<String> {
        Ok(crate::APP_ID.into())
    }
    async fn supported_uri_schemes(&self) -> fdo::Result<Vec<String>> {
        Ok(vec![])
    }
    async fn supported_mime_types(&self) -> fdo::Result<Vec<String>> {
        Ok(vec![])
    }
}

impl PlayerInterface for Service {
    async fn next(&self) -> fdo::Result<()> {
        self.send("next")
    }
    async fn previous(&self) -> fdo::Result<()> {
        self.send("previous")
    }
    async fn pause(&self) -> fdo::Result<()> {
        self.send("pause")
    }
    async fn play_pause(&self) -> fdo::Result<()> {
        self.on_player(|player| player.play_pause())
    }
    async fn stop(&self) -> fdo::Result<()> {
        self.send("stop")
    }
    async fn play(&self) -> fdo::Result<()> {
        self.send("play")
    }
    async fn seek(&self, offset: Time) -> fdo::Result<()> {
        let position = lock(&self.shared).position + to_seconds(offset);
        self.on_player(move |player| player.seek(position))
    }
    async fn set_position(&self, track: TrackId, position: Time) -> fdo::Result<()> {
        // The spec says to ignore requests for a song that is no longer playing.
        if track != self.state().mpris_track_id() {
            return Ok(());
        }
        self.on_player(move |player| player.seek(to_seconds(position)))
    }
    async fn open_uri(&self, _: String) -> fdo::Result<()> {
        Err(fdo::Error::NotSupported(
            "Opening links is not supported.".into(),
        ))
    }
    async fn playback_status(&self) -> fdo::Result<PlaybackStatus> {
        Ok(self.state().playback_status())
    }
    async fn loop_status(&self) -> fdo::Result<LoopStatus> {
        Ok(self.state().loop_status())
    }
    async fn set_loop_status(&self, status: LoopStatus) -> zbus::Result<()> {
        let mode = match status {
            LoopStatus::None => 0,
            LoopStatus::Track => 1,
            LoopStatus::Playlist => 2,
        };
        Ok(self
            .on_player(move |player| player.send("repeat", &[("mode", f64::from(mode).into())]))?)
    }
    async fn rate(&self) -> fdo::Result<PlaybackRate> {
        Ok(1.0)
    }
    async fn set_rate(&self, _: PlaybackRate) -> zbus::Result<()> {
        Ok(())
    }
    async fn shuffle(&self) -> fdo::Result<bool> {
        Ok(self.state().shuffle)
    }
    async fn set_shuffle(&self, on: bool) -> zbus::Result<()> {
        Ok(self.on_player(move |player| player.send("shuffle", &[("on", on.into())]))?)
    }
    async fn metadata(&self) -> fdo::Result<Metadata> {
        Ok(self.state().metadata())
    }
    async fn volume(&self) -> fdo::Result<Volume> {
        Ok(self.state().volume)
    }
    async fn set_volume(&self, volume: Volume) -> zbus::Result<()> {
        let volume = volume.clamp(0.0, 1.0);
        Ok(self.on_player(move |player| player.send("volume", &[("volume", volume.into())]))?)
    }
    async fn position(&self) -> fdo::Result<Time> {
        Ok(to_time(lock(&self.shared).position))
    }
    async fn minimum_rate(&self) -> fdo::Result<PlaybackRate> {
        Ok(1.0)
    }
    async fn maximum_rate(&self) -> fdo::Result<PlaybackRate> {
        Ok(1.0)
    }
    async fn can_go_next(&self) -> fdo::Result<bool> {
        Ok(self.state().can_skip())
    }
    async fn can_go_previous(&self) -> fdo::Result<bool> {
        Ok(self.state().can_skip())
    }
    async fn can_play(&self) -> fdo::Result<bool> {
        Ok(self.state().has_track())
    }
    async fn can_pause(&self) -> fdo::Result<bool> {
        Ok(self.state().has_track())
    }
    async fn can_seek(&self) -> fdo::Result<bool> {
        Ok(self.state().can_skip())
    }
    async fn can_control(&self) -> fdo::Result<bool> {
        Ok(true)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reports_only_changes() {
        let idle = State::default();
        let playing = State {
            track_id: "i.a-1".into(),
            title: "Song".into(),
            playing: true,
            ..State::default()
        };
        let paused = State {
            playing: false,
            ..playing.clone()
        };

        assert!(playing.changes_since(&playing).is_empty());
        assert_eq!(
            paused.changes_since(&playing),
            [Property::PlaybackStatus(PlaybackStatus::Paused)]
        );
        assert!(
            playing
                .changes_since(&idle)
                .contains(&Property::CanPlay(true))
        );
        let live = State {
            live: true,
            ..playing.clone()
        };
        let changes = live.changes_since(&playing);
        assert!(changes.contains(&Property::CanGoNext(false)));
        assert!(!changes.contains(&Property::CanPause(false)));
        assert_ne!(playing.mpris_track_id(), TrackId::NO_TRACK);
    }
}
