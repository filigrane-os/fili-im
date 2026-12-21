// Window management of the compositor, driven from the window panel of the toolbar. Only niri is supported: its
// actions are run on the focused window (the one the user just clicked in) through `niri msg action`. The names are
// checked against a fixed list, so nothing but a window action can be run from the interface.
use std::process::{Command, Stdio};

// Every action the window panel offers (FiliWindowPanel.qml of the fili-ui kit), in niri's own spelling
pub const ACTIONS: &[&str] = &[
    "fullscreen-window",
    "toggle-windowed-fullscreen",
    "maximize-column",
    "maximize-window-to-edges",
    "expand-column-to-available-width",
    "switch-preset-column-width",
    "switch-preset-window-height",
    "reset-window-height",
    "center-column",
    "center-window",
    "toggle-window-floating",
    "move-column-left",
    "move-column-right",
    "move-window-up",
    "move-window-down",
    "consume-or-expel-window-left",
    "consume-or-expel-window-right",
    "toggle-column-tabbed-display",
    "move-window-to-workspace-up",
    "move-window-to-workspace-down",
    "move-window-to-monitor-left",
    "move-window-to-monitor-right",
    "screenshot-window",
    "toggle-overview",
];

// Whether the session runs niri (its socket is announced in the environment) and the `niri` program is there
pub fn available() -> bool {
    std::env::var_os("NIRI_SOCKET").is_some_and(|s| !s.is_empty()) && on_path("niri")
}

fn on_path(program: &str) -> bool {
    std::env::var_os("PATH").is_some_and(|p| std::env::split_paths(&p).any(|d| d.join(program).is_file()))
}

// Runs one action of the list without waiting for it; false when the name is not on the list or niri is absent
pub fn run(name: &str) -> bool {
    if name == "minimize" {
        // niri has no minimize: `fili-window` puts the window aside and the taskbar brings it back
        return available()
            && Command::new("fili-window")
                .arg("minimize")
                .stdin(Stdio::null())
                .stdout(Stdio::null())
                .stderr(Stdio::null())
                .spawn()
                .is_ok();
    }
    if !ACTIONS.contains(&name) || !available() {
        return false;
    }
    Command::new("niri")
        .args(["msg", "action", name])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .is_ok()
}

// First numbers of the array that follows `"key":[` in niri's JSON (compact), for example `"window_size":[1431,567]`
fn numbers(json: &str, key: &str, count: usize) -> Option<Vec<f64>> {
    let at = json.find(&format!("\"{key}\":["))? + key.len() + 4;
    let list: Vec<f64> = json[at..].split(']').next()?.split(',').filter_map(|n| n.trim().parse().ok()).collect();
    (list.len() >= count).then_some(list)
}

fn number(json: &str, key: &str) -> Option<f64> {
    let at = json.find(&format!("\"{key}\":"))? + key.len() + 3;
    json[at..].split([',', '}']).next()?.trim().parse().ok()
}

// Which panel actions describe the focused window as it is now (their names, comma separated): floating, filling the
// width of the screen (maximize column, fill the width), covering the whole screen (maximize to edges). niri does not
// report the rest (centered, tabbed, presets), so the panel cannot show it.
pub fn state() -> String {
    if !available() {
        return String::new();
    }
    let run = |args: &[&str]| {
        Command::new("niri")
            .args(args)
            .stdin(Stdio::null())
            .stderr(Stdio::null())
            .output()
            .map(|o| String::from_utf8_lossy(&o.stdout).into_owned())
            .unwrap_or_default()
    };
    let window = run(&["msg", "-j", "focused-window"]);
    let mut on = state_of(&window, &run(&["msg", "-j", "focused-output"]));
    if stacked(&window, &run(&["msg", "-j", "windows"])) {
        on.push("stacked");
    }
    on.join(",")
}

// Whether the focused window shares its column with other tiled windows: the "join" actions then take it out of the
// column instead of merging it into the neighbour, and the column actions (tabs, move up/down) have something to act on
fn stacked(window: &str, windows: &str) -> bool {
    let key = |w: &str| Some((number(w, "workspace_id")?, numbers(w, "pos_in_scrolling_layout", 2)?[0]));
    let Some(mine) = key(window) else { return false };
    windows.split("{\"id\":").skip(1).filter(|w| !w.contains("\"is_floating\":true") && key(w) == Some(mine)).count() > 1
}

fn state_of(window: &str, output: &str) -> Vec<&'static str> {
    let mut on = Vec::new();
    let floating = window.contains("\"is_floating\":true");
    if floating {
        on.push("toggle-window-floating");
    }
    // The size that counts is the logical one (the "modes" of the output also have a width and a height)
    let logical = output.find("\"logical\"").map_or("", |i| &output[i..]);
    let (Some(size), Some(out_w), Some(out_h)) =
        (numbers(window, "window_size", 2), number(logical, "width"), number(logical, "height"))
    else {
        return on;
    };
    if !floating {
        if size[0] >= out_w * 0.95 {
            on.push("maximize-column");
            on.push("expand-column-to-available-width");
        }
        if size[0] >= out_w - 1.0 && size[1] >= out_h - 1.0 {
            on.push("maximize-window-to-edges");
        }
    }
    on
}

// Opening a link hands it to the default application of its kind (the browser for a web link). A browser that is
// already running only opens a tab in its window, and Wayland does not let it take the focus, so the user would stay
// in Conversations. Once xdg-open has handed the link over, the handler's window is focused through niri: the most
// recently used one at once, or a new one as soon as it maps (a few seconds at most).
pub fn open_and_focus(target: &str) {
    let Ok(mut child) =
        Command::new("xdg-open").arg(target).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).spawn()
    else {
        return;
    };
    let names = if available() { handler_app_ids(target) } else { Vec::new() };
    std::thread::spawn(move || {
        let _ = child.wait();
        if names.is_empty() {
            return;
        }
        for _ in 0..50 {
            if let Some((id, focused)) = handler_window(&names) {
                if !focused {
                    let _ = Command::new("niri")
                        .args(["msg", "action", "focus-window", "--id", &id.to_string()])
                        .stdin(Stdio::null())
                        .stdout(Stdio::null())
                        .stderr(Stdio::null())
                        .status();
                }
                return;
            }
            std::thread::sleep(std::time::Duration::from_millis(100));
        }
    });
}

// The window of the handler the user used last (by niri's focus time), and whether it already has the focus
fn handler_window(names: &[String]) -> Option<(u64, bool)> {
    let out = Command::new("niri").args(["msg", "-j", "windows"]).stdin(Stdio::null()).stderr(Stdio::null()).output().ok()?;
    let list: serde_json::Value = serde_json::from_slice(&out.stdout).ok()?;
    pick_window(&list, names)
}

fn pick_window(list: &serde_json::Value, names: &[String]) -> Option<(u64, bool)> {
    let stamp = |w: &serde_json::Value| {
        let t = &w["focus_timestamp"];
        (t["secs"].as_u64().unwrap_or(0), t["nanos"].as_u64().unwrap_or(0))
    };
    list.as_array()?
        .iter()
        .filter(|w| w["app_id"].as_str().is_some_and(|a| names.contains(&a.to_lowercase())))
        .max_by_key(|w| stamp(w))
        .and_then(|w| Some((w["id"].as_u64()?, w["is_focused"].as_bool().unwrap_or(false))))
}

// The app-ids the default handler of a link or file may use: the name of its desktop entry and its StartupWMClass
fn handler_app_ids(target: &str) -> Vec<String> {
    let query = |args: &[&str]| {
        Command::new("xdg-mime")
            .args(args)
            .stdin(Stdio::null())
            .stderr(Stdio::null())
            .output()
            .ok()
            .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
            .filter(|s| !s.is_empty())
    };
    let kind = match target.strip_prefix("file://") {
        Some(path) => query(&["query", "filetype", &percent_decode(path)]),
        None if target.starts_with('/') => query(&["query", "filetype", target]),
        None => target.split_once(':').map(|(scheme, _)| format!("x-scheme-handler/{scheme}")),
    };
    let Some(desktop) = kind.and_then(|k| query(&["query", "default", &k])) else { return Vec::new() };
    let desktop = desktop.lines().next().unwrap_or_default().to_string();
    let mut names = vec![desktop.trim_end_matches(".desktop").to_lowercase()];
    if let Some(class) = desktop_file(&desktop).and_then(|text| startup_wm_class(&text)) {
        names.push(class.to_lowercase());
    }
    names.dedup();
    names
}

fn desktop_file(id: &str) -> Option<String> {
    let home = std::env::var_os("XDG_DATA_HOME")
        .map(std::path::PathBuf::from)
        .or_else(|| std::env::var_os("HOME").map(|h| std::path::Path::new(&h).join(".local/share")));
    let dirs = std::env::var("XDG_DATA_DIRS").unwrap_or_else(|_| "/usr/local/share:/usr/share".into());
    home.into_iter()
        .chain(dirs.split(':').filter(|d| !d.is_empty()).map(std::path::PathBuf::from))
        .find_map(|d| std::fs::read_to_string(d.join("applications").join(id)).ok())
}

fn startup_wm_class(text: &str) -> Option<String> {
    let mut main = false;
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with('[') {
            main = line == "[Desktop Entry]";
        } else if main && let Some(v) = line.strip_prefix("StartupWMClass=") {
            return Some(v.trim().to_string()).filter(|v| !v.is_empty());
        }
    }
    None
}

fn percent_decode(text: &str) -> String {
    let bytes = text.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        let hex = |b: u8| (b as char).to_digit(16);
        if bytes[i] == b'%'
            && i + 2 < bytes.len()
            && let (Some(h), Some(l)) = (hex(bytes[i + 1]), hex(bytes[i + 2]))
        {
            // two hexadecimal digits: at most 0xff
            let b = u8::try_from(h * 16 + l).unwrap_or(u8::MAX);
            out.push(b);
            i += 3;
        } else {
            out.push(bytes[i]);
            i += 1;
        }
    }
    String::from_utf8_lossy(&out).into_owned()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_bar_panel_calls_fili_im_by_name() {
        // fili-im is a package (/usr/bin): ~/.local/bin/fili-im (FiliTheme.bin) only exists on a development machine
        let qml =
            std::fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/shell/fili-bar/messages/MessagesPanel.qml")).unwrap();
        assert!(!qml.contains("FiliTheme.bin + \"/fili-im"), "MessagesPanel.qml calls fili-im through FiliTheme.bin");
    }

    #[test]
    fn the_last_used_handler_window_is_picked() {
        let list: serde_json::Value = serde_json::from_str(
            r#"[
            {"id":1,"app_id":"google-chrome","is_focused":false,"focus_timestamp":{"secs":10,"nanos":0}},
            {"id":2,"app_id":"fili-im","is_focused":true,"focus_timestamp":{"secs":30,"nanos":0}},
            {"id":3,"app_id":"Google-chrome","is_focused":false,"focus_timestamp":{"secs":20,"nanos":5}}
        ]"#,
        )
        .unwrap();
        assert_eq!(pick_window(&list, &["google-chrome".into()]), Some((3, false)));
        assert_eq!(pick_window(&list, &["firefox".into()]), None);
    }

    #[test]
    fn desktop_entry_class_and_paths() {
        let text = "[Desktop Entry]\nName=Chrome\nStartupWMClass=google-chrome\n[Desktop Action new]\nStartupWMClass=other\n";
        assert_eq!(startup_wm_class(text).as_deref(), Some("google-chrome"));
        assert_eq!(startup_wm_class("[Desktop Entry]\nName=x\n"), None);
        assert_eq!(percent_decode("/tmp/a%20b%C3%A9.pdf"), "/tmp/a bé.pdf");
        assert_eq!(percent_decode("/tmp/100%"), "/tmp/100%");
    }

    #[test]
    fn state_of_a_window() {
        let out = r#"{"name":"eDP-1","modes":[{"width":2560,"height":1600}],"logical":{"x":0,"y":0,"width":1462,"height":914,"scale":1.75}}"#;
        let tiled = r#"{"id":1,"is_floating":false,"layout":{"window_size":[1431,567],"tile_size":[1430.8,566.8]}}"#;
        let full = r#"{"id":1,"is_floating":false,"layout":{"window_size":[1462,914]}}"#;
        let small = r#"{"id":1,"is_floating":true,"layout":{"window_size":[700,500]}}"#;
        assert_eq!(state_of(tiled, out), vec!["maximize-column", "expand-column-to-available-width"]);
        assert_eq!(state_of(full, out), vec!["maximize-column", "expand-column-to-available-width", "maximize-window-to-edges"]);
        assert_eq!(state_of(small, out), vec!["toggle-window-floating"]);
        assert!(state_of("", "").is_empty());
    }

    #[test]
    fn stacked_columns() {
        let me = r#"{"id":1,"workspace_id":3,"is_floating":false,"layout":{"pos_in_scrolling_layout":[2,1]}}"#;
        let one = r#"[{"id":1,"workspace_id":3,"is_floating":false,"layout":{"pos_in_scrolling_layout":[2,1]}},{"id":2,"workspace_id":3,"is_floating":false,"layout":{"pos_in_scrolling_layout":[1,1]}}]"#;
        let two = r#"[{"id":1,"workspace_id":3,"is_floating":false,"layout":{"pos_in_scrolling_layout":[2,1]}},{"id":2,"workspace_id":3,"is_floating":false,"layout":{"pos_in_scrolling_layout":[2,2]}}]"#;
        assert!(!stacked(me, one));
        assert!(stacked(me, two));
        assert!(!stacked("", two));
    }

    #[test]
    fn only_listed_actions_run() {
        assert!(!run("quit"));
        assert!(!run("spawn-sh"));
        assert!(!run(""));
    }

    // Every action the panel shows is on the list, and every listed action is in the panel
    #[cfg(feature = "gui")]
    #[test]
    fn the_panel_and_the_list_agree() {
        let qml = std::fs::read_to_string(std::path::Path::new(env!("FILI_UI_THEME_QML")).with_file_name("FiliWindowPanel.qml"))
            .unwrap();
        let used: Vec<&str> = qml.split("action: \"").skip(1).filter_map(|t| t.split('"').next()).collect();
        for u in &used {
            assert!(ACTIONS.contains(u), "{u} is shown but not allowed");
        }
        for a in ACTIONS {
            assert!(used.contains(a), "{a} is allowed but not shown");
        }
    }
}
