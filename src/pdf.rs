//! Pictures of the pages of a received PDF, drawn by poppler (`pdfinfo`, `pdftoppm`) when the window asks for them.
//! The file is untrusted: it only goes to these programs, with a time limit, and nothing is kept when they fail.

use std::path::Path;
use std::process::Stdio;
use std::time::Duration;

use tokio::process::Command;

const LIMIT: Duration = Duration::from_secs(20);

/// Number of pages, `None` when the file cannot be read (damaged, password) or poppler is missing.
pub async fn page_count(file: &Path) -> Option<u32> {
    let run = Command::new("pdfinfo")
        .arg(file)
        .env("LC_ALL", "C")
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .kill_on_drop(true)
        .output();
    let out = tokio::time::timeout(LIMIT, run).await.ok()?.ok()?;
    if !out.status.success() {
        return None;
    }
    pages_of(&String::from_utf8_lossy(&out.stdout))
}

fn pages_of(info: &str) -> Option<u32> {
    // The title of the document is printed first and is the sender's text: the real line is the last one
    info.lines().rev().find_map(|l| l.strip_prefix("Pages:")).and_then(|n| n.trim().parse().ok()).filter(|n| *n > 0)
}

/// Draws page `page` (from 1) into `dest` (a .png), its longest side `size` pixels.
pub async fn render(file: &Path, page: u32, size: u32, dest: &Path) -> Option<()> {
    // Written beside, then renamed: the window never reads half a picture
    let stem = dest.with_extension(format!("part{}", std::process::id()));
    let part = std::path::PathBuf::from(format!("{}.png", stem.display()));
    let page = page.to_string();
    let run = Command::new("pdftoppm")
        .args(["-png", "-singlefile", "-f", &page, "-l", &page, "-scale-to", &size.to_string()])
        .arg(file)
        .arg(&stem)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .kill_on_drop(true)
        .status();
    let ok = matches!(tokio::time::timeout(LIMIT, run).await, Ok(Ok(s)) if s.success()) && std::fs::rename(&part, dest).is_ok();
    if !ok {
        let _ = std::fs::remove_file(&part);
    }
    ok.then_some(())
}

#[cfg(test)]
mod tests {
    use super::pages_of;

    #[test]
    fn pages_line_of_pdfinfo() {
        assert_eq!(pages_of("Title: x\nPages:           12\nEncrypted: no\n"), Some(12));
        assert_eq!(pages_of("Title: a\nPages: 999\nPages:  2\n"), Some(2));
        assert_eq!(pages_of("Pages: 0\n"), None);
        assert_eq!(pages_of("Title: x\n"), None);
    }
}
