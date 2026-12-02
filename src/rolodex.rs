//! The address book of Filigrane (Rolodex, `fili-contact`) when it is installed: it gives a name to the numbers that
//! Conversations only knows as numbers (a contact of a platform whose address book the user never shared). Optional, read only:
//! without it, or when it does not answer within three seconds, nothing changes.
use std::{
    collections::HashMap,
    io::Read,
    process::{Command, Stdio},
    time::{Duration, Instant},
};

use serde_json::Value;

const TIMEOUT: Duration = Duration::from_secs(3);
const MAX_BYTES: u64 = 16 * 1024 * 1024;

/// The digits of a phone number (`+33 6 12…` -> `33612…`)
pub fn digits(phone: &str) -> String {
    phone.chars().filter(char::is_ascii_digit).collect()
}

/// `fili-contact list --json`, None when it is not installed, fails or is too slow
fn list() -> Option<Value> {
    let mut child = Command::new("fili-contact")
        .args(["list", "--json"])
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .ok()?;
    let mut out = child.stdout.take()?;
    let reader = std::thread::spawn(move || {
        let mut bytes = Vec::new();
        let _ = (&mut out).take(MAX_BYTES).read_to_end(&mut bytes);
        bytes
    });
    let end = Instant::now() + TIMEOUT;
    loop {
        match child.try_wait() {
            Ok(Some(status)) if status.success() => break,
            Ok(Some(_)) | Err(_) => return None,
            Ok(None) if Instant::now() >= end => {
                let _ = child.kill();
                let _ = child.wait();
                return None;
            }
            Ok(None) => std::thread::sleep(Duration::from_millis(10)),
        }
    }
    serde_json::from_slice(&reader.join().ok()?).ok()
}

/// Name of each number the book knows, by its digits; people whose name is only an address or a number are left out
pub fn names() -> HashMap<String, String> {
    names_of(&list().unwrap_or(Value::Null))
}

fn names_of(list: &Value) -> HashMap<String, String> {
    let mut out = HashMap::new();
    for p in list.as_array().into_iter().flatten() {
        let name = p["name"].as_str().unwrap_or("").trim();
        if name.is_empty() || name.contains('@') || !name.chars().any(char::is_alphabetic) {
            continue;
        }
        for phone in p["phones"].as_array().into_iter().flatten().filter_map(Value::as_str) {
            out.entry(digits(phone)).or_insert_with(|| name.to_string());
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_by_the_digits_of_each_number() {
        let list = serde_json::json!([
            {"name": "Sam", "phones": ["+33612345678", "+33 7 00 00 00 00"]},
            {"name": "+33611111111", "phones": ["+33611111111"]},
            {"name": "", "phones": ["+33622222222"]}
        ]);
        let n = names_of(&list);
        assert_eq!(n.get("33612345678").map(String::as_str), Some("Sam"));
        assert_eq!(n.get("33700000000").map(String::as_str), Some("Sam"));
        assert!(!n.contains_key("33611111111") && !n.contains_key("33622222222"));
    }
}
