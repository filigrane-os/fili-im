// Theme of the window. The theme is read by the kit (fili_ui::theme): ~/.config/filigrane/fili-im.toml over the
// shared theme.toml over the theme in use ([theme] base) over the reference.
use fili_ui::theme as kit;
use std::{path::PathBuf};

const APP: &str = "fili-im";

fn config_dir() -> PathBuf {
    let base = std::env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .filter(|p| p.is_absolute())
        .unwrap_or_else(|| PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(".config"));
    base.join("filigrane")
}

pub fn path() -> PathBuf {
    config_dir().join("fili-im.toml")
}

// Theme merged by the kit's reader: the application's file over theme.toml over the theme in use ([theme] base)
// over the reference, as JSON
pub fn theme_json() -> String {
    kit::theme_json(Some(APP))
}
