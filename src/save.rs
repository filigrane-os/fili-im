//! "Save to Downloads" of a received file: a copy in the user's download folder (`XDG_DOWNLOAD_DIR` of
//! `~/.config/user-dirs.dirs`, else ~/Downloads), under the file's name with an extension from its type when the platform
//! gave none, and never over an existing file ("photo (2).jpg").

use std::fs;
use std::path::{Path, PathBuf};

/// Copies `src` into the download folder and returns where it landed.
pub fn to_downloads(src: &Path, name: &str, mime: &str) -> std::io::Result<PathBuf> {
    let dir = download_dir();
    fs::create_dir_all(&dir)?;
    let dest = free_path(&dir, &file_name(name, mime, src));
    fs::copy(src, &dest)?;
    Ok(dest)
}

fn download_dir() -> PathBuf {
    let home = std::env::var_os("HOME").map_or_else(|| PathBuf::from("/tmp"), PathBuf::from);
    let config = std::env::var_os("XDG_CONFIG_HOME").map_or_else(|| home.join(".config"), PathBuf::from);
    fs::read_to_string(config.join("user-dirs.dirs"))
        .ok()
        .and_then(|text| user_dir(&text, &home))
        .unwrap_or_else(|| home.join("Downloads"))
}

/// `XDG_DOWNLOAD_DIR="$HOME`/…" of user-dirs.dirs
fn user_dir(text: &str, home: &Path) -> Option<PathBuf> {
    let line = text.lines().map(str::trim).find(|l| l.starts_with("XDG_DOWNLOAD_DIR="))?;
    let value = line["XDG_DOWNLOAD_DIR=".len()..].trim_matches('"');
    let path = match value.strip_prefix("$HOME") {
        Some(rest) => home.join(rest.trim_start_matches('/')),
        None => PathBuf::from(value),
    };
    (path.is_absolute() && path != home).then_some(path)
}

/// The name to save under: the platform's name without any folder part, with an extension from the type when it has
/// none (Google Messages names a picture "1780").
fn file_name(name: &str, mime: &str, src: &Path) -> String {
    let base = Path::new(name).file_name().and_then(|n| n.to_str()).unwrap_or("").trim();
    let base = if base.is_empty() || base.starts_with('.') {
        src.file_name().and_then(|n| n.to_str()).unwrap_or("file").to_string()
    } else {
        base.to_string()
    };
    if Path::new(&base).extension().is_some() {
        return base;
    }
    match extension(mime) {
        Some(ext) => format!("{base}.{ext}"),
        None => base,
    }
}

fn extension(mime: &str) -> Option<&'static str> {
    Some(match mime.split(';').next().unwrap_or("").trim() {
        "image/jpeg" => "jpg",
        "image/png" => "png",
        "image/gif" => "gif",
        "image/webp" => "webp",
        "image/heic" => "heic",
        "video/mp4" => "mp4",
        "video/3gpp" => "3gp",
        "video/quicktime" => "mov",
        "audio/ogg" => "ogg",
        "audio/mpeg" => "mp3",
        "audio/mp4" | "audio/aac" => "m4a",
        "audio/amr" => "amr",
        "application/pdf" => "pdf",
        "text/vcard" | "text/x-vcard" => "vcf",
        _ => return None,
    })
}

/// `dir/name`, or `dir/stem (N).ext` with the first N that is free
fn free_path(dir: &Path, name: &str) -> PathBuf {
    let first = dir.join(name);
    if !first.exists() {
        return first;
    }
    let p = Path::new(name);
    let stem = p.file_stem().and_then(|s| s.to_str()).unwrap_or(name);
    let ext = p.extension().and_then(|e| e.to_str()).map(|e| format!(".{e}")).unwrap_or_default();
    // a free name always comes: the directory holds finitely many files
    #[allow(clippy::maybe_infinite_iter)]
    (2..).map(|n| dir.join(format!("{stem} ({n}){ext}"))).find(|c| !c.exists()).unwrap()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn name_gets_an_extension_from_its_type() {
        let src = Path::new("/x/6987-1780");
        assert_eq!(file_name("1780", "image/jpeg", src), "1780.jpg");
        assert_eq!(file_name("photo.png", "image/jpeg", src), "photo.png");
        assert_eq!(file_name("../../etc/passwd", "", src), "passwd");
        assert_eq!(file_name("", "application/pdf", src), "6987-1780.pdf");
    }

    #[test]
    fn download_dir_from_user_dirs() {
        let home = Path::new("/home/u");
        let text = "# comment\nXDG_DESKTOP_DIR=\"$HOME/Desktop\"\nXDG_DOWNLOAD_DIR=\"$HOME/Téléchargements\"\n";
        assert_eq!(user_dir(text, home), Some(PathBuf::from("/home/u/Téléchargements")));
        assert_eq!(user_dir("XDG_DOWNLOAD_DIR=\"$HOME/\"\n", home), None);
    }

    #[test]
    fn never_over_an_existing_file() {
        let dir = std::env::temp_dir().join(format!("fili-im-save-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        fs::write(dir.join("a.jpg"), b"1").unwrap();
        fs::write(dir.join("a (2).jpg"), b"2").unwrap();
        assert_eq!(free_path(&dir, "a.jpg"), dir.join("a (3).jpg"));
        assert_eq!(free_path(&dir, "b"), dir.join("b"));
        fs::remove_dir_all(&dir).unwrap();
    }
}
