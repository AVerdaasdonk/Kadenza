//! Serves the static player page on loopback. MusicKit JS and Widevine need a real,
//! secure origin, and http://localhost counts as one. No secrets are served here:
//! tokens reach the page through the web channel only.

use std::io::{BufRead, BufReader, Read, Write};
use std::net::{Ipv4Addr, TcpListener, TcpStream};
use std::thread;
use std::time::Duration;

/// Fixed: the port is part of the origin that MusicKit's stored login belongs to.
const PORT: u16 = 47613;
pub const URL: &str = "http://localhost:47613/";

const MAX_REQUEST_SIZE: u64 = 64 * 1024;
const APPLE_MUSICKIT: &str = "https://js-cdn.music.apple.com/musickit/v3/musickit.js";

/// Path to a stand-in for MusicKit JS, for development without an Apple key.
pub const FAKE_MUSICKIT: &str = "KADENZA_FAKE_MUSICKIT";

pub fn start() -> std::io::Result<()> {
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, PORT))?;
    thread::spawn(move || {
        for stream in listener.incoming().flatten() {
            // Chromium opens idle spare connections, so one must not block the next.
            thread::spawn(move || serve(stream));
        }
    });
    Ok(())
}

fn serve(mut stream: TcpStream) -> Option<()> {
    stream
        .set_read_timeout(Some(Duration::from_secs(10)))
        .ok()?;
    let mut lines = BufReader::new(stream.try_clone().ok()?.take(MAX_REQUEST_SIZE)).lines();
    let request = lines.next()?.ok()?;
    lines
        .find(|line| line.as_ref().map_or(true, String::is_empty))?
        .ok()?;

    let (status, content_type, body) = match respond(&request) {
        Some((content_type, body)) => ("200 OK", content_type, body),
        None => ("404 Not Found", "text/plain", String::new()),
    };
    write!(
        stream,
        "HTTP/1.1 {status}\r\nContent-Type: {content_type}; charset=utf-8\r\nContent-Length: {}\r\n\
         Cache-Control: no-store\r\nConnection: close\r\n\r\n{body}",
        body.len()
    )
    .ok()
}

fn respond(request: &str) -> Option<(&'static str, String)> {
    const JAVASCRIPT: &str = "text/javascript";
    let path = request.strip_prefix("GET ")?.split(' ').next()?;
    let fake = std::env::var_os(FAKE_MUSICKIT);
    match path {
        "/" => {
            let page = include_str!("../web/index.html");
            let page = if fake.is_some() {
                page.replace(APPLE_MUSICKIT, "/fake-musickit.js")
            } else {
                page.into()
            };
            Some(("text/html", page))
        }
        "/cache.js" => Some((JAVASCRIPT, include_str!("../web/cache.js").into())),
        "/bridge.js" => Some((JAVASCRIPT, include_str!("../web/bridge.js").into())),
        "/fake-musickit.js" => Some((JAVASCRIPT, std::fs::read_to_string(fake?).ok()?)),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn serves_only_known_paths() {
        assert!(
            respond("GET / HTTP/1.1")
                .unwrap()
                .1
                .contains(APPLE_MUSICKIT)
        );
        assert!(respond("GET /bridge.js HTTP/1.1").is_some());
        assert!(respond("GET /cache.js HTTP/1.1").is_some());
        assert!(respond("GET /../Cargo.toml HTTP/1.1").is_none());
        assert!(respond("POST / HTTP/1.1").is_none());
    }

    #[test]
    fn url_matches_port() {
        assert_eq!(URL, format!("http://localhost:{PORT}/"));
    }
}
