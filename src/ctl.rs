//! Control of an open window: `fili-im ctl [--pid PID] action NAME` runs a menu command in it.
//! The fili-bar menu (appmenu/fili-im.json) calls this instead of simulating key presses.
//! One socket per window process: $XDG_RUNTIME_DIR/fili-im/windows/<pid>.sock, one command per connection
//! ("action<TAB>NAME"), answered by a JSON line {"ok":true} or {"ok":false,"error":"..."}.
use std::{
    fs,
    io::{Read, Write},
    os::unix::net::{UnixListener, UnixStream},
    path::{Path, PathBuf},
    time::Duration,
};

/// The commands of the window (menu entries); the interface runs them by name.
pub const ACTIONS: &[&str] = &[
    "new-conversation",
    "search",
    "search-all",
    "next-conversation",
    "previous-conversation",
    "back",
    "forward",
    "next-tab",
    "previous-tab",
    "close-tab",
    "reply",
    "shortcuts",
    "mark-read",
    "private-reading",
    "toggle-sidebar",
    "refresh",
    "add-account",
    "pair",
    "about",
    "close",
    "all",
    "unread-box",
    "window-actions",
    "toggle-window-buttons",
    "toggle-header",
    "toggle-footer",
    // Test hooks of the attention colours (not in the menu)
    "attention",
    "attention-clear",
    "debug",
    "restart-service",
    "copy",
    "select-all",
    "focus-composer",
    "contact-info",
    "chat-background",
    "record-voice",
    "quick-look",
    "status-available",
    "status-away",
    "status-busy",
    "status-offline",
];

/// `open-chat:<id>`: show a conversation (from a notification or the bar panel).
fn is_open_chat(name: &str) -> bool {
    name.strip_prefix("open-chat:").is_some_and(|id| !id.is_empty() && id.len() < 12 && id.bytes().all(|b| b.is_ascii_digit()))
}

/// `attach<TAB>CHAT<TAB>PATH` becomes `attach:CHAT:PATH` for the interface, which puts the file in the message being
/// written to that conversation (nothing is sent).
fn attachment(request: &str) -> Option<String> {
    let (chat, path) = request.split_once('\t')?;
    let file = Path::new(path);
    (is_open_chat(&format!("open-chat:{chat}")) && file.is_absolute() && file.is_file()).then(|| format!("attach:{chat}:{path}"))
}

/// Puts files in the message being written to a conversation, starting the window when there is none.
pub fn attach(chat: i64, files: &[PathBuf]) -> Result<(), String> {
    show_window(&[]);
    for file in files {
        // Debug on purpose: the refused names hold a tab or a newline, which it shows escaped
        #[allow(clippy::unnecessary_debug_formatting)]
        let path =
            file.to_str().filter(|p| !p.contains(['\n', '\t'])).ok_or_else(|| format!("unsupported file name: {file:?}"))?;
        request(None, &format!("attach\t{chat}\t{path}\n"))?;
    }
    focus_existing();
    Ok(())
}

/// Shows the file chooser of a conversation, starting the window when there is none.
pub fn pick(chat: i64) -> Result<(), String> {
    show_window(&[]);
    request(None, &format!("pick\t{chat}\n"))?;
    focus_existing();
    Ok(())
}

/// Shows one message of a conversation, starting the window when there is none.
pub fn reveal(chat: i64, message: i64) -> Result<(), String> {
    show_window(&[]);
    request(None, &format!("reveal\t{chat}\t{message}\n"))?;
    focus_existing();
    Ok(())
}

fn dir() -> Option<PathBuf> {
    let dir = PathBuf::from(std::env::var_os("XDG_RUNTIME_DIR")?).join("fili-im").join("windows");
    fs::create_dir_all(&dir).ok()?;
    Some(dir)
}

fn answer(request: &str) -> (String, Option<String>) {
    // Only the line end is dropped: a file name may end with a space
    let request = request.trim_end_matches('\n');
    let (verb, name) = request.split_once('\t').unwrap_or((request, ""));
    if verb == "attach" {
        return match attachment(name) {
            Some(command) => ("{\"ok\":true}".into(), Some(command)),
            None => ("{\"ok\":false,\"error\":\"not a file or not a conversation\"}".into(), None),
        };
    }
    if verb == "pick" {
        return if is_open_chat(&format!("open-chat:{name}")) {
            ("{\"ok\":true}".into(), Some(format!("pick:{name}")))
        } else {
            ("{\"ok\":false,\"error\":\"not a conversation\"}".into(), None)
        };
    }
    if verb == "reveal" {
        let number = |n: &str| !n.is_empty() && n.len() < 12 && n.bytes().all(|b| b.is_ascii_digit());
        return match name.split_once('\t').filter(|(chat, message)| number(chat) && number(message)) {
            Some((chat, message)) => ("{\"ok\":true}".into(), Some(format!("reveal:{chat}:{message}"))),
            None => ("{\"ok\":false,\"error\":\"not a message\"}".into(), None),
        };
    }
    if verb == "action" && (ACTIONS.contains(&name) || is_open_chat(name)) {
        ("{\"ok\":true}".into(), Some(name.to_owned()))
    } else if verb == "action" {
        (format!("{{\"ok\":false,\"error\":\"unknown action: {}\"}}", name.replace(['"', '\\'], "")), None)
    } else {
        ("{\"ok\":false,\"error\":\"unknown command\"}".into(), None)
    }
}

/// Listen for commands in a thread (asleep on accept); `on_action` gets each valid action name.
pub fn serve(on_action: impl Fn(String) + Send + 'static) {
    let Some(dir) = dir() else { return };
    // Sockets of windows that are gone are never removed by their owner: sweep them (a reused pid must not match one)
    for e in fs::read_dir(&dir).into_iter().flatten().flatten() {
        let path = e.path();
        if path.extension().is_some_and(|x| x == "sock") && !alive(&path.file_stem().unwrap_or_default().to_string_lossy()) {
            let _ = fs::remove_file(path);
        }
    }
    let sock = dir.join(format!("{}.sock", std::process::id()));
    let _ = fs::remove_file(&sock);
    let Ok(listener) = UnixListener::bind(&sock) else { return };
    let _ = fs::set_permissions(&sock, std::os::unix::fs::PermissionsExt::from_mode(0o600));
    std::thread::spawn(move || {
        for mut c in listener.incoming().flatten() {
            let _ = c.set_read_timeout(Some(Duration::from_secs(2)));
            let mut text = String::new();
            let _ = (&mut c).take(8192).read_to_string(&mut text);
            let (reply, action) = answer(&text);
            if let Some(name) = action {
                on_action(name);
            }
            let _ = c.write_all(format!("{reply}\n").as_bytes());
        }
    });
}

/// A running process: a window that was killed stays a zombie (state Z) until its parent waits for it, and its socket
/// must not count, or no window could open any more.
fn alive(pid: &str) -> bool {
    if pid.is_empty() || !pid.bytes().all(|b| b.is_ascii_digit()) {
        return false;
    }
    let Ok(stat) = fs::read_to_string(Path::new("/proc").join(pid).join("stat")) else { return false };
    // "pid (comm) S ...": comm may hold spaces and parentheses, the state follows the last ')'
    let state = stat.rsplit_once(')').and_then(|(_, rest)| rest.trim_start().chars().next());
    state.is_some_and(|c| c != 'Z' && c != 'X')
}

/// The socket of the requested pid, otherwise of the most recently started window.
fn target(pid: Option<&str>) -> Option<PathBuf> {
    let dir = dir()?;
    if let Some(pid) = pid.filter(|p| !p.is_empty() && p.bytes().all(|b| b.is_ascii_digit())) {
        let s = dir.join(format!("{pid}.sock"));
        return (alive(pid) && s.exists()).then_some(s);
    }
    let mut socks: Vec<_> = fs::read_dir(&dir)
        .ok()?
        .flatten()
        .filter(|e| e.path().extension().is_some_and(|x| x == "sock"))
        .filter(|e| alive(&e.path().file_stem().unwrap_or_default().to_string_lossy()))
        .filter_map(|e| Some((e.metadata().ok()?.modified().ok()?, e.path())))
        .collect();
    socks.sort();
    socks.pop().map(|(_, p)| p)
}

/// Starting Facteur while a window is already open: focus that one (through niri, which owns focus on Filigrane)
/// instead of opening a second. True when a window exists, whether or not niri could focus it.
pub fn focus_existing() -> bool {
    let Some(sock) = target(None) else { return false };
    let Some(pid) = sock.file_stem().and_then(|s| s.to_str()).and_then(|s| s.parse::<u64>().ok()) else { return false };
    let windows = std::process::Command::new("niri").args(["msg", "-j", "windows"]).output().ok();
    let id = windows
        .and_then(|o| serde_json::from_slice::<serde_json::Value>(&o.stdout).ok())
        .and_then(|v| v.as_array()?.iter().find(|w| w["pid"].as_u64() == Some(pid))?["id"].as_u64());
    if let Some(id) = id {
        let _ = std::process::Command::new("niri").args(["msg", "action", "focus-window", "--id", &id.to_string()]).status();
    }
    true
}

/// Run window actions in the open window, starting the window first when there is none (a notification was clicked
/// while Conversations was closed). Waits a few seconds for the new window's control socket.
pub fn show_window(actions: &[String]) {
    if target(None).is_none() {
        let Ok(exe) = std::env::current_exe() else { return };
        let child = std::process::Command::new(exe)
            .stdin(std::process::Stdio::null())
            .stdout(std::process::Stdio::null())
            .stderr(std::process::Stdio::null())
            .spawn();
        // Waited for when it ends, so the daemon does not keep it as a zombie
        if let Ok(mut child) = child {
            std::thread::spawn(move || {
                let _ = child.wait();
            });
        }
        for _ in 0..50 {
            if target(None).is_some() {
                break;
            }
            std::thread::sleep(Duration::from_millis(100));
        }
        // The window loads its list before it can open a conversation
        std::thread::sleep(Duration::from_millis(1200));
    }
    for action in actions {
        let _ = run(&["action".to_string(), action.clone()]);
    }
}

/// One command to a window; Ok carries its answer.
fn request(pid: Option<&str>, line: &str) -> Result<String, String> {
    let sock = target(pid).ok_or("no fili-im window")?;
    let mut c = UnixStream::connect(sock).map_err(|e| e.to_string())?;
    c.set_read_timeout(Some(Duration::from_secs(5))).ok();
    c.write_all(line.as_bytes()).map_err(|e| e.to_string())?;
    c.shutdown(std::net::Shutdown::Write).ok();
    let mut reply = String::new();
    let _ = c.read_to_string(&mut reply);
    let reply = reply.trim().to_owned();
    if reply.starts_with("{\"ok\":true") { Ok(reply) } else { Err(reply) }
}

const USAGE: &str = "usage: fili-im ctl [--pid PID] action NAME | actions";

/// `fili-im ctl ...` (arguments after `ctl`): prints the JSON answer; Err carries the reason.
pub fn run(args: &[String]) -> Result<String, String> {
    let (pid, rest) = match args {
        [flag, pid, rest @ ..] if flag == "--pid" => (Some(pid.as_str()), rest),
        _ => (None, args),
    };
    match rest {
        [verb] if verb == "actions" => {
            Ok(format!("[{}]", ACTIONS.iter().map(|a| format!("\"{a}\"")).collect::<Vec<_>>().join(",")))
        }
        [verb, name] if verb == "action" => request(pid, &format!("action\t{name}\n")),
        _ => Err(USAGE.into()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_a_real_file_of_a_conversation_is_attached() {
        let file = std::env::temp_dir().join(format!("fili-im-attach {} ", std::process::id()));
        fs::write(&file, "x").unwrap();
        let path = file.to_str().unwrap();
        assert_eq!(answer(&format!("attach\t7\t{path}\n")).1, Some(format!("attach:7:{path}")));
        assert_eq!(answer(&format!("attach\tx\t{path}\n")).1, None);
        assert_eq!(answer("attach\t7\tCargo.toml\n").1, None, "absolute paths only");
        assert_eq!(answer("attach\t7\t/\n").1, None, "files only");
        assert_eq!(answer("pick\t7\n").1.as_deref(), Some("pick:7"));
        assert_eq!(answer("pick\tx\n").1, None);
        assert_eq!(answer("reveal\t7\t4210\n").1.as_deref(), Some("reveal:7:4210"));
        assert_eq!(answer("reveal\t7\n").1, None);
        assert_eq!(answer("reveal\t7\t-1\n").1, None);
        assert_eq!(answer(&format!("action\tattach:7:{path}\n")).1, None, "not an action");
        fs::remove_file(file).unwrap();
    }

    #[test]
    fn a_zombie_window_is_not_alive() {
        assert!(alive(&std::process::id().to_string()));
        assert!(!alive("999999999"));
        assert!(!alive("../self"), "only pids");
        // Ended but not waited for: a zombie, like a killed window whose parent has not reaped it
        let mut child = std::process::Command::new("true").spawn().unwrap();
        let pid = child.id().to_string();
        for _ in 0..100 {
            if !alive(&pid) {
                break;
            }
            std::thread::sleep(Duration::from_millis(20));
        }
        assert!(Path::new("/proc").join(&pid).is_dir(), "still listed in /proc");
        assert!(!alive(&pid));
        child.wait().unwrap();
    }

    #[test]
    fn known_action_is_forwarded() {
        let (reply, action) = answer("action\treply\n");
        assert_eq!(reply, "{\"ok\":true}");
        assert_eq!(action.as_deref(), Some("reply"));
    }

    #[test]
    fn a_conversation_can_be_opened_by_id_only() {
        assert!(is_open_chat("open-chat:42"));
        assert!(!is_open_chat("open-chat:"));
        assert!(!is_open_chat("open-chat:4;rm"));
        assert_eq!(answer("action\topen-chat:7\n").1.as_deref(), Some("open-chat:7"));
    }

    #[test]
    fn unknown_action_is_refused() {
        let (reply, action) = answer("action\trm -rf\n");
        assert!(reply.contains("\"ok\":false"));
        assert!(action.is_none());
        assert!(answer("nope").0.contains("unknown command"));
    }

    #[test]
    fn usage_without_a_command() {
        assert!(run(&[]).is_err());
        assert!(run(&["actions".into()]).unwrap().contains("new-conversation"));
    }
}
