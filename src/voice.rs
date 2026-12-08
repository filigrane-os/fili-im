//! Voice messages: the microphone recorded to an Ogg Opus file (`pw-record` piped to `opusenc`), shared by the window
//! and `fili-im voice` (the panel of the bar).
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};

/// A recording in progress.
pub struct Recording {
    capture: Child,
    encoder: Child,
    pub path: PathBuf,
}

/// A new file name for a recording, in the private runtime directory.
pub fn new_path() -> PathBuf {
    let dir = crate::paths::runtime_dir();
    let _ = crate::paths::private_dir(&dir);
    let stamp = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_millis()).unwrap_or(0);
    dir.join(format!("voice-{stamp}.ogg"))
}

/// Only the recordings made here are removed (`voice-*.ogg` in the runtime directory).
pub fn discard(path: &Path) {
    let ours = path.parent() == Some(crate::paths::runtime_dir().as_path())
        && path.file_name().is_some_and(|n| n.to_string_lossy().starts_with("voice-") && n.to_string_lossy().ends_with(".ogg"));
    if ours {
        let _ = std::fs::remove_file(path);
    }
}

/// None when `pw-record` or `opusenc` cannot be started. The microphone never outlives the program: the capture gets
/// SIGTERM when its parent dies, however it dies (`setpriv --pdeathsig`).
pub fn start(path: &Path) -> Option<Recording> {
    let mut capture = Command::new("setpriv")
        .args(["--pdeathsig", "TERM", "pw-record", "--rate", "48000", "--channels", "1", "--format", "s16", "-"])
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .ok()?;
    let pipe = capture.stdout.take()?;
    let encoder = Command::new("opusenc")
        .args(["--raw", "--raw-rate", "48000", "--raw-chan", "1", "--raw-bits", "16", "--quiet", "--bitrate", "32", "-"])
        .arg(path)
        .stdin(Stdio::from(pipe))
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn();
    match encoder {
        Ok(encoder) => Some(Recording { capture, encoder, path: path.to_owned() }),
        Err(_) => {
            let _ = capture.kill();
            let _ = capture.wait();
            None
        }
    }
}

impl Recording {
    /// Ends the capture; the encoder sees the end of its input and finishes the file. True when the file is complete.
    pub fn stop(mut self) -> bool {
        // SAFETY: signalling a child process this value owns and has not waited for.
        unsafe { libc::kill(self.capture.id() as i32, libc::SIGTERM) };
        let _ = self.capture.wait();
        self.encoder.wait().map(|s| s.success()).unwrap_or(false)
    }
}

/// Length in seconds of an Ogg Opus file (the voice messages), None for anything else: the position of the last page
/// less the pre-skip of the header, at the 48 kHz Opus counts in.
pub fn seconds(path: &Path) -> Option<u64> {
    if std::fs::metadata(path).ok()?.len() > 32 << 20 {
        return None;
    }
    opus_seconds(&std::fs::read(path).ok()?)
}

fn opus_seconds(data: &[u8]) -> Option<u64> {
    if !data.starts_with(b"OggS") {
        return None;
    }
    let head = data.windows(8).take(200).position(|w| w == b"OpusHead")?;
    let skip = u16::from_le_bytes(data.get(head + 10..head + 12)?.try_into().ok()?);
    let last = data.windows(4).rposition(|w| w == b"OggS")?;
    let position = u64::from_le_bytes(data.get(last + 6..last + 14)?.try_into().ok()?);
    Some((position.checked_sub(u64::from(skip))? + 24_000) / 48_000)
}

#[cfg(test)]
mod tests {
    #[test]
    fn length_of_an_opus_file() {
        let mut data = b"OggS".to_vec();
        data.extend([0; 24]);
        data.extend(b"OpusHead");
        data.extend([1, 1, 0x38, 0x01]); // version, channels, pre-skip 312
        data.extend(b"OggS\0\0");
        data.extend((48_000u64 * 7 + 312).to_le_bytes());
        assert_eq!(super::opus_seconds(&data), Some(7));
        assert_eq!(super::opus_seconds(b"RIFF....WAVE"), None);
    }
}
