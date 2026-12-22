//! Rust core for the CRM mobile app.
//!
//! The Flutter layer talks to this crate over a tiny C ABI (see `lib.rs`):
//! every call takes strings and returns a heap JSON envelope
//! `{"ok":true,"data":...}` or `{"ok":false,"error":{kind,status,message,body}}`,
//! freed with `crm_string_free`. All HTTP, URL handling, auth and model
//! parsing live here so the UI only renders.

use std::ffi::CStr;
use std::ffi::CString;
use std::panic::catch_unwind;
use std::ptr;

pub use api::{normalize_base_url, ApiError, Session};
pub use models::{LoginResult, ServerInfo, User};

pub use std::os::raw::c_char;

mod api;
mod models;

fn to_c(s: String) -> *mut c_char {
    // JSON never contains NUL; strip defensively so CString cannot fail.
    CString::new(s.replace('\0', "")).unwrap_or_default().into_raw()
}

fn read_c(s: *const c_char) -> String {
    if s.is_null() {
        return String::new();
    }
    unsafe { CStr::from_ptr(s) }.to_string_lossy().into_owned()
}

fn error_json(kind: &str, message: &str) -> String {
    serde_json::json!({"ok": false, "error": {"kind": kind, "status": null, "message": message}}).to_string()
}

/// Run an FFI body, converting panics into a JSON error instead of unwinding
/// across the C boundary (which would abort the whole app).
fn guard(f: impl FnOnce() -> String) -> *mut c_char {
    match catch_unwind(std::panic::AssertUnwindSafe(f)) {
        Ok(s) => to_c(s),
        Err(_) => to_c(error_json("internal", "The CRM core hit an unexpected error.")),
    }
}

fn envelope<T: serde::Serialize>(r: Result<T, ApiError>) -> String {
    match r {
        Ok(v) => serde_json::json!({"ok": true, "data": v}).to_string(),
        Err(e) => serde_json::json!({"ok": false, "error": e}).to_string(),
    }
}

/// Borrow a session pointer, or fail softly on null.
fn with_session<R>(s: *mut Session, f: impl FnOnce(&mut Session) -> R, fallback: R) -> R {
    if s.is_null() {
        return fallback;
    }
    f(unsafe { &mut *s })
}

/// Version of the Rust core, as a static C string.
#[no_mangle]
pub extern "C" fn crm_core_version() -> *const c_char {
    static VERSION: &str = concat!(env!("CARGO_PKG_VERSION"), "\0");
    VERSION.as_ptr() as *const c_char
}

/// Normalize what the user typed into a server base URL
/// ("crm.example.com/" -> "https://crm.example.com").
#[no_mangle]
pub extern "C" fn crm_normalize_url(input: *const c_char) -> *mut c_char {
    guard(|| envelope(normalize_base_url(&read_c(input))))
}

/// Create a session for a server, or NULL when the URL is unusable.
#[no_mangle]
pub extern "C" fn crm_session_new(base_url: *const c_char) -> *mut Session {
    match catch_unwind(|| Session::new(&read_c(base_url))) {
        Ok(Ok(s)) => Box::into_raw(Box::new(s)),
        _ => ptr::null_mut(),
    }
}

#[no_mangle]
pub extern "C" fn crm_session_free(s: *mut Session) {
    if ! s.is_null() {
        drop(unsafe { Box::from_raw(s) });
    }
}

/// The normalized base URL this session talks to.
#[no_mangle]
pub extern "C" fn crm_session_base_url(s: *mut Session) -> *mut c_char {
    guard(|| {
        envelope(with_session(s, |sess| Ok(sess.base_url().to_string()), Err(ApiError::config("Session is closed."))))
    })
}

/// Restore a token saved from a previous login (device keychain).
#[no_mangle]
pub extern "C" fn crm_set_token(s: *mut Session, token: *const c_char) -> *mut c_char {
    guard(|| {
        envelope(with_session(
            s,
            |sess| {
                sess.set_token(Some(&read_c(token)));
                Ok(serde_json::json!({"ok": true}))
            },
            Err(ApiError::config("Session is closed.")),
        ))
    })
}

#[no_mangle]
pub extern "C" fn crm_login(s: *mut Session, email: *const c_char, password: *const c_char, code: *const c_char, device_name: *const c_char) -> *mut c_char {
    guard(|| {
        envelope(with_session(
            s,
            |sess| sess.login(&read_c(email), &read_c(password), &read_c(code), &read_c(device_name)),
            Err(ApiError::config("Session is closed.")),
        ))
    })
}

#[no_mangle]
pub extern "C" fn crm_logout(s: *mut Session) -> *mut c_char {
    guard(|| envelope(with_session(s, |sess| sess.logout(), Err(ApiError::config("Session is closed.")))))
}

#[no_mangle]
pub extern "C" fn crm_me(s: *mut Session) -> *mut c_char {
    guard(|| envelope(with_session(s, |sess| sess.me(), Err(ApiError::config("Session is closed.")))))
}

/// GET an API path (e.g. "api/v1/clients?q=acme") and return the JSON body.
#[no_mangle]
pub extern "C" fn crm_get(s: *mut Session, path: *const c_char) -> *mut c_char {
    guard(|| envelope(with_session(s, |sess| sess.get(&read_c(path)), Err(ApiError::config("Session is closed.")))))
}

/// POST JSON to an API path; an empty body sends `{}`.
#[no_mangle]
pub extern "C" fn crm_post(s: *mut Session, path: *const c_char, body_json: *const c_char) -> *mut c_char {
    guard(|| envelope(with_session(s, |sess| sess.post(&read_c(path), &read_c(body_json)), Err(ApiError::config("Session is closed.")))))
}

/// PUT JSON to an API path (record updates); an empty body sends `{}`.
#[no_mangle]
pub extern "C" fn crm_put(s: *mut Session, path: *const c_char, body_json: *const c_char) -> *mut c_char {
    guard(|| envelope(with_session(s, |sess| sess.put(&read_c(path), &read_c(body_json)), Err(ApiError::config("Session is closed.")))))
}

/// DELETE an API path (record removal).
#[no_mangle]
pub extern "C" fn crm_delete(s: *mut Session, path: *const c_char) -> *mut c_char {
    guard(|| envelope(with_session(s, |sess| sess.delete(&read_c(path)), Err(ApiError::config("Session is closed.")))))
}

/// Free any string returned by this library.
#[no_mangle]
pub extern "C" fn crm_string_free(s: *mut c_char) {
    if ! s.is_null() {
        drop(unsafe { CString::from_raw(s) });
    }
}
