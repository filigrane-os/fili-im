//! The name this process shows in ps, top, pgrep and pkill. A service of the application is `<app>-<role>`
//! (fili-mail-daemon) so it is never mistaken for the window, which keeps the program name; the kernel keeps 15 bytes.

/// Names the calling thread `name`: the whole process when called from the main thread at start.
pub fn set(name: &str) {
    #[cfg(target_os = "linux")]
    if let Ok(c) = std::ffi::CString::new(name) {
        // SAFETY: PR_SET_NAME reads a NUL-terminated string, which `c` is for the length of the call
        unsafe { libc::prctl(libc::PR_SET_NAME, c.as_ptr() as libc::c_ulong, 0, 0, 0) };
    }
    #[cfg(not(target_os = "linux"))]
    let _ = name;
}

#[cfg(all(test, target_os = "linux"))]
mod tests {
    #[test]
    fn the_thread_takes_the_name_cut_to_15_bytes() {
        std::thread::spawn(|| {
            super::set("fili-test-daemon");
            let comm = std::fs::read_to_string("/proc/thread-self/comm").unwrap();
            assert_eq!(comm.trim_end(), "fili-test-daemo");
        })
        .join()
        .unwrap();
    }
}
