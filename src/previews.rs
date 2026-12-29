//! The link previews already fetched (page cards, titles of videos), kept in one small file so a conversation shows them
//! at once, at their final size, and the site is not asked again each time the window is opened. Only previews that were
//! found are kept, for 30 days; the file is readable by the user only.

use serde_json::{Map, Value, json};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};

const KEEP: u64 = 30 * 86_400;
const MOST: usize = 500;

static PREVIEWS: Mutex<Option<Map<String, Value>>> = Mutex::new(None);

fn file() -> PathBuf {
    crate::paths::state_dir().join("previews.json")
}

fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs())
}

fn age(entry: &Value, now: u64) -> u64 {
    now.saturating_sub(entry["at"].as_u64().unwrap_or(0))
}

/// The previews of a file that are still fresh; none when it is missing or unreadable.
fn read(path: &Path, now: u64) -> Map<String, Value> {
    let text = std::fs::read_to_string(path).unwrap_or_default();
    let mut all: Map<String, Value> = serde_json::from_str(&text).unwrap_or_default();
    all.retain(|_, e| e["preview"].is_object() && age(e, now) < KEEP);
    all
}

fn add(all: &mut Map<String, Value>, url: &str, preview: &Value, now: u64) {
    all.insert(url.to_string(), json!({ "at": now, "preview": preview }));
    while all.len() > MOST {
        let Some(oldest) = all.iter().max_by_key(|(_, e)| age(e, now)).map(|(k, _)| k.clone()) else { return };
        all.remove(&oldest);
    }
}

fn write(path: &Path, all: &Map<String, Value>) -> std::io::Result<()> {
    use std::os::unix::fs::OpenOptionsExt;
    if let Some(dir) = path.parent() {
        crate::paths::private_dir(dir)?;
    }
    let tmp = path.with_extension("json.new");
    let _ = std::fs::remove_file(&tmp);
    let mut out = std::fs::OpenOptions::new().write(true).create_new(true).mode(0o600).open(&tmp)?;
    out.write_all(Value::Object(all.clone()).to_string().as_bytes())?;
    std::fs::rename(&tmp, path)
}

/// The preview kept for a link.
pub fn known(url: &str) -> Option<Value> {
    let mut guard = PREVIEWS.lock().unwrap();
    guard.get_or_insert_with(|| read(&file(), now())).get(url).map(|e| e["preview"].clone())
}

/// Keep the preview of a link. An empty one (the site did not answer) is not kept: it is asked again next time.
pub fn remember(url: &str, preview: &Value) {
    if preview.get("title").is_none() && preview.get("image").is_none() {
        return;
    }
    let mut guard = PREVIEWS.lock().unwrap();
    let all = guard.get_or_insert_with(|| read(&file(), now()));
    add(all, url, preview, now());
    if let Err(e) = write(&file(), all) {
        eprintln!("fili-im: the link previews could not be saved: {e}");
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn kept_on_disk_until_too_old() {
        use std::os::unix::fs::PermissionsExt;
        let dir = std::env::temp_dir().join(format!("fili-im-previews-{}", std::process::id()));
        let path = dir.join("previews.json");
        let mut all = Map::new();
        add(&mut all, "https://a.example/", &json!({ "title": "A" }), 1_000);
        write(&path, &all).unwrap();
        assert_eq!(std::fs::metadata(&path).unwrap().permissions().mode() & 0o777, 0o600);
        assert_eq!(read(&path, 2_000)["https://a.example/"]["preview"]["title"], "A");
        assert!(read(&path, 1_000 + KEEP).is_empty());
        std::fs::write(&path, "not json").unwrap();
        assert!(read(&path, 2_000).is_empty());
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn the_oldest_leaves_first() {
        let mut all = Map::new();
        for i in 0..=MOST {
            add(&mut all, &format!("https://{i}.example/"), &json!({ "title": "x" }), 1_000 + i as u64);
        }
        assert_eq!(all.len(), MOST);
        assert!(!all.contains_key("https://0.example/"));
    }
}
