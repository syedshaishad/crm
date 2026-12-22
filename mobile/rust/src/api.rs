//! HTTP session against a customer's own CRM server.

use std::time::Duration;

use reqwest::blocking::{Client, RequestBuilder, Response};
use serde::Serialize;
use serde_json::Value;
use url::Url;

use crate::models::{LoginResult, User};

/// Structured error handed to Dart: `kind` is "config" | "network" | "http" |
/// "parse"; `status` is the HTTP code when there was a response; `body` keeps
/// the server's JSON so the UI can show field errors.
#[derive(Debug, Clone, Serialize)]
pub struct ApiError {
    pub kind: String,
    pub status: Option<u16>,
    pub message: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub body: Option<Value>,
}

impl ApiError {
    pub fn config(message: impl Into<String>) -> Self {
        Self { kind: "config".into(), status: None, message: message.into(), body: None }
    }

    pub fn network(message: impl Into<String>) -> Self {
        Self { kind: "network".into(), status: None, message: message.into(), body: None }
    }

    pub fn parse() -> Self {
        Self { kind: "parse".into(), status: None, message: "The server sent an unexpected response. Is this a CRM server?".into(), body: None }
    }

    pub fn http(status: u16, body: Option<Value>) -> Self {
        let message = body
            .as_ref()
            .and_then(|b| b.get("message"))
            .and_then(|m| m.as_str())
            .map(str::to_string)
            .unwrap_or_else(|| match status {
                401 => "Invalid credentials.".into(),
                403 => "Not allowed.".into(),
                404 => "Not found.".into(),
                419 | 429 => "Too many attempts, try again in a minute.".into(),
                s if s >= 500 => format!("Server error ({s})."),
                s => format!("Request failed ({s})."),
            });
        Self { kind: "http".into(), status: Some(status), message, body }
    }

    /// True when the server asked for a two-factor code.
    pub fn needs_twofa(&self) -> bool {
        self.body.as_ref().and_then(|b| b.get("twofa")).and_then(|t| t.as_bool()).unwrap_or(false)
    }
}

/// Turn what the user typed into a base URL: validates it, drops the
/// trailing slash but keeps a sub-path (a CRM can live at
/// https://example.com/crm). A missing scheme defaults to https, except for
/// local/private hosts (LAN servers speak plain http far more often).
pub fn normalize_base_url(input: &str) -> Result<String, ApiError> {
    let t = input.trim().trim_end_matches('/');
    if t.is_empty() {
        return Err(ApiError::config("Enter your server address."));
    }
    let with_scheme = if t.starts_with("http://") || t.starts_with("https://") {
        t.to_string()
    } else if t.contains("://") {
        return Err(ApiError::config("Use an http:// or https:// server address."));
    } else {
        let probe = Url::parse(&format!("http://{t}")).map_err(|_| ApiError::config("That does not look like a server address."))?;
        if is_local_host(probe.host_str().unwrap_or("")) {
            format!("http://{t}")
        } else {
            format!("https://{t}")
        }
    };
    let u = Url::parse(&with_scheme).map_err(|_| ApiError::config("That does not look like a server address."))?;
    if ! matches!(u.scheme(), "http" | "https") || u.host_str().is_none() {
        return Err(ApiError::config("Use an http:// or https:// server address."));
    }
    Ok(u.as_str().trim_end_matches('/').to_string())
}

/// Loopback, RFC 1918 and mDNS names: servers on the customer's own network.
fn is_local_host(host: &str) -> bool {
    let h = host.trim_matches(|c| c == '[' || c == ']').to_ascii_lowercase();
    if h == "localhost" || h.ends_with(".local") {
        return true;
    }
    match h.parse::<std::net::IpAddr>() {
        Ok(std::net::IpAddr::V4(v4)) => v4.is_loopback() || v4.is_private() || v4.is_link_local(),
        Ok(std::net::IpAddr::V6(v6)) => v6.is_loopback(),
        Err(_) => false,
    }
}

/// One logged-in (or about-to-log-in) server connection. Opaque to Dart.
pub struct Session {
    client: Client,
    base_url: String,
    token: Option<String>,
}

impl Session {
    pub fn new(base_url: &str) -> Result<Self, ApiError> {
        let client = Client::builder()
            .timeout(Duration::from_secs(30))
            .connect_timeout(Duration::from_secs(15))
            .user_agent(concat!("crm-mobile/", env!("CARGO_PKG_VERSION")))
            .build()
            .map_err(|e| ApiError::config(e.to_string()))?;
        Self::with_client(base_url, client)
    }

    fn with_client(base_url: &str, client: Client) -> Result<Self, ApiError> {
        Ok(Self { client, base_url: normalize_base_url(base_url)?, token: None })
    }

    pub fn base_url(&self) -> &str {
        &self.base_url
    }

    pub fn token(&self) -> Option<&str> {
        self.token.as_deref()
    }

    pub fn set_token(&mut self, token: Option<&str>) {
        self.token = token.filter(|t| ! t.is_empty()).map(str::to_string);
    }

    fn url(&self, path: &str) -> String {
        format!("{}/{}", self.base_url, path.trim_start_matches('/'))
    }

    fn send(&self, req: RequestBuilder) -> Result<Value, ApiError> {
        let req = match &self.token {
            Some(t) => req.bearer_auth(t),
            None => req,
        };
        let res = req.send().map_err(|e| ApiError::network(friendly_network_error(&e)))?;
        parse_response(res)
    }

    /// Exchange email/password (+ 2FA code) for a token; stores it in the session.
    pub fn login(&mut self, email: &str, password: &str, code: &str, device_name: &str) -> Result<LoginResult, ApiError> {
        let mut body = serde_json::json!({
            "email": email,
            "password": password,
            "device_name": if device_name.is_empty() { "Mobile app" } else { device_name },
        });
        if ! code.is_empty() {
            body["code"] = Value::String(code.to_string());
        }
        let v = self.send(self.client.post(self.url("api/v1/login")).json(&body))?;
        let result: LoginResult = serde_json::from_value(v).map_err(|_| ApiError::parse())?;
        self.token = Some(result.token.clone());
        Ok(result)
    }

    /// Revoke this device's token and forget it locally.
    pub fn logout(&mut self) -> Result<Value, ApiError> {
        let v = self.send(self.client.post(self.url("api/v1/logout")))?;
        self.token = None;
        Ok(v)
    }

    /// Refresh the signed-in profile.
    pub fn me(&self) -> Result<User, ApiError> {
        let v = self.send(self.client.get(self.url("api/v1/me")))?;
        serde_json::from_value(v.get("user").cloned().unwrap_or(Value::Null)).map_err(|_| ApiError::parse())
    }

    pub fn get(&self, path: &str) -> Result<Value, ApiError> {
        self.send(self.client.get(self.url(path)))
    }

    pub fn post(&self, path: &str, body: &str) -> Result<Value, ApiError> {
        let payload = parse_body(body)?;
        self.send(self.client.post(self.url(path)).json(&payload))
    }

    pub fn put(&self, path: &str, body: &str) -> Result<Value, ApiError> {
        let payload = parse_body(body)?;
        self.send(self.client.put(self.url(path)).json(&payload))
    }

    pub fn delete(&self, path: &str) -> Result<Value, ApiError> {
        self.send(self.client.delete(self.url(path)))
    }
}

fn parse_body(body: &str) -> Result<Value, ApiError> {
    if body.trim().is_empty() {
        return Ok(Value::Object(Default::default()));
    }
    serde_json::from_str(body).map_err(|_| ApiError::config("Invalid JSON payload."))
}

fn parse_response(res: Response) -> Result<Value, ApiError> {
    let status = res.status().as_u16();
    let text = res.text().unwrap_or_default();
    let body: Option<Value> = serde_json::from_str(&text).ok();
    if (200..300).contains(&status) {
        body.ok_or_else(ApiError::parse)
    } else {
        Err(ApiError::http(status, body))
    }
}

fn friendly_network_error(e: &reqwest::Error) -> String {
    let detail = e.to_string().to_lowercase();
    if detail.contains("certificate") || detail.contains("tls") || detail.contains("handshake") {
        // Self-signed, expired or plain-HTTP-on-443: name the real problem.
        return "The server's HTTPS certificate could not be verified. Check the address (http:// for local servers) or the certificate on the server.".into();
    }
    if e.is_timeout() {
        "The server took too long to answer.".into()
    } else if e.is_connect() {
        "Could not reach the server. Check the address and your connection.".into()
    } else {
        format!("Network error: {e}")
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::{Read, Write};
    use std::net::TcpListener;
    use std::thread;

    #[test]
    fn normalizes_server_urls() {
        assert_eq!(normalize_base_url("example.com").unwrap(), "https://example.com");
        assert_eq!(normalize_base_url(" https://example.com/crm/ ").unwrap(), "https://example.com/crm");
        assert_eq!(normalize_base_url("http://192.168.1.5:8080").unwrap(), "http://192.168.1.5:8080");
        assert_eq!(normalize_base_url("https://example.com").unwrap(), "https://example.com");
        // Local/private hosts default to plain http (LAN servers).
        assert_eq!(normalize_base_url("192.168.1.111:8000").unwrap(), "http://192.168.1.111:8000");
        assert_eq!(normalize_base_url("localhost:8000").unwrap(), "http://localhost:8000");
        assert_eq!(normalize_base_url("10.0.0.5").unwrap(), "http://10.0.0.5");
        assert!(normalize_base_url("   ").is_err());
        assert!(normalize_base_url("ftp://example.com").is_err());
    }

    /// Minimal one-request-per-response HTTP server on localhost.
    fn fake_server(responses: Vec<(u16, &'static str)>) -> (String, thread::JoinHandle<Vec<String>>) {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = listener.local_addr().unwrap();
        let handle = thread::spawn(move || {
            let mut seen = Vec::new();
            for (status, body) in responses {
                let (mut stream, _) = listener.accept().unwrap();
                let mut buf = [0u8; 16384];
                let n = stream.read(&mut buf).unwrap();
                seen.push(String::from_utf8_lossy(&buf[..n]).to_string());
                let reason = if status == 200 { "OK" } else { "Error" };
                let resp = format!("HTTP/1.1 {status} {reason}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}", body.len());
                stream.write_all(resp.as_bytes()).unwrap();
            }
            seen
        });
        (format!("http://{addr}"), handle)
    }

    fn test_session(base: &str) -> Session {
        // Ignore any system proxy so the localhost fake server is reachable.
        let client = Client::builder().no_proxy().build().unwrap();
        Session::with_client(base, client).unwrap()
    }

    #[test]
    fn login_stores_token_and_requests_send_bearer() {
        let (base, handle) = fake_server(vec![
            (200, r#"{"token":"t-123","user":{"id":1,"name":"A","email":"a@x.test","role":"admin","can":{}},"server":{"name":"CRM","version":"1.0"}}"#),
            (200, r#"{"ok":true}"#),
        ]);
        let mut s = test_session(&base);
        let login = s.login("a@x.test", "pw", "", "test-device").unwrap();
        assert_eq!(login.token, "t-123");
        assert_eq!(s.token(), Some("t-123"));
        s.get("api/v1/ping").unwrap();

        let requests = handle.join().unwrap();
        assert!(requests[0].starts_with("POST /api/v1/login"));
        assert!(requests[0].contains("a@x.test"));
        // reqwest sends header names lowercase on HTTP/1.1.
        assert!(requests[1].to_lowercase().contains("authorization: bearer t-123"));
    }

    #[test]
    fn put_sends_the_method_and_json_body() {
        let (base, handle) = fake_server(vec![(200, r#"{"id":1,"name":"Renamed"}"#)]);
        let s = test_session(&base);
        let v = s.put("api/v1/clients/1", r#"{"name":"Renamed"}"#).unwrap();
        assert_eq!(v["name"], "Renamed");
        let requests = handle.join().unwrap();
        assert!(requests[0].starts_with("PUT /api/v1/clients/1"));
        assert!(requests[0].contains("Renamed"));
    }

    #[test]
    fn delete_sends_the_method() {
        let (base, handle) = fake_server(vec![(200, r#"{"message":"Deleted."}"#)]);
        let s = test_session(&base);
        let v = s.delete("api/v1/clients/1").unwrap();
        assert_eq!(v["message"], "Deleted.");
        let requests = handle.join().unwrap();
        assert!(requests[0].starts_with("DELETE /api/v1/clients/1"));
    }

    #[test]
    fn http_errors_carry_the_server_message() {
        let (base, handle) = fake_server(vec![(401, r#"{"message":"Invalid credentials."}"#)]);
        let mut s = test_session(&base);
        let err = s.login("a@x.test", "wrong", "", "").unwrap_err();
        assert_eq!(err.kind, "http");
        assert_eq!(err.status, Some(401));
        assert_eq!(err.message, "Invalid credentials.");
        assert!(s.token().is_none());
        handle.join().unwrap();
    }

    #[test]
    fn two_factor_errors_are_flagged() {
        let (base, handle) = fake_server(vec![(401, r#"{"message":"Two-factor code required.","twofa":true}"#)]);
        let mut s = test_session(&base);
        let err = s.login("a@x.test", "pw", "", "").unwrap_err();
        assert!(err.needs_twofa());
        handle.join().unwrap();
    }

    #[test]
    fn restore_token_from_storage() {
        let (base, handle) = fake_server(vec![(200, r#"{"user":{"id":2,"name":"B","email":"b@x.test","role":"staff","can":{}}}"#)]);
        let mut s = test_session(&base);
        s.set_token(Some("saved-token"));
        let me = s.me().unwrap();
        assert_eq!(me.email, "b@x.test");
        let requests = handle.join().unwrap();
        assert!(requests[0].to_lowercase().contains("authorization: bearer saved-token"));
    }
}
