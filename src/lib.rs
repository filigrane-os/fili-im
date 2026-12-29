//! Conversations (fili-im): Filigrane's instant messaging. The daemon owns the store and the connectors; the window
//! and the CLI are its clients.
pub mod client;
pub mod ctl;
pub mod daemon;
pub mod logs;
pub mod paths;
pub mod pdf;
pub mod policy;
pub mod preview;
pub mod previews;
pub mod process_name;
pub mod protocol;
pub mod rolodex;
pub mod save;
pub mod store;
// The FFI calls without a safe wrapper (libc, a Qt symbol): the only unsafe code outside the cxx-qt bridge
#[allow(unsafe_code)]
pub mod sys;
pub mod voice;
pub mod window;
pub mod window_parts;
#[cfg(feature = "gui")]
extern crate self as fili_im;
#[cfg(feature = "gui")]
pub mod gui;
