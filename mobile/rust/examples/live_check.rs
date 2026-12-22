//! One-shot live check: proves HTTPS works with the bundled root store.
//! Usage: cargo run --example live_check -- https://example.com

use crm_core::Session;

fn main() {
    let url = std::env::args().nth(1).expect("usage: live_check <url>");
    let session = Session::new(&url).expect("valid url");
    println!("base: {}", session.base_url());
    match session.get("") {
        Ok(v) => println!("OK: {}", v),
        Err(e) => println!("ERR: {:?}", e),
    }
}
