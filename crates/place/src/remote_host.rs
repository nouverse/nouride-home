//! The address of a Nouride that runs on another computer, which this one opens instead of running its own: a
//! computer at home reached through a Cloudflare tunnel, a machine on the same network or the same tailnet, or any
//! machine with an HTTPS address in front of it.
//!
//! A person is handed that address once and types it, so what is taken is generous: with or without a scheme, with a
//! port, or the dashboard's own address pasted out of a chat. With no scheme, a private address is `http` (a Nouride on
//! the same network has no certificate) and any other name `https` (a tunnel is https). `http` is taken to a private
//! address only: over the internet a dashboard is a login, and a password on the wire. Pure, so every shape a person
//! may type is tested; the cases are `spec/fixtures/remote-address.json`, which every app reads.

use std::net::{Ipv4Addr, Ipv6Addr};

use url::{Host, Url};

const DASHBOARD_PATH: &str = "/dashboard";
/// Long enough for a tunnel's own name, short enough that nothing else is in there.
const MAX: usize = 200;
/// What a strict URI parser (Android's `java.net.URI`) refuses and a browser's quietly mends.
const NEVER_IN_AN_ADDRESS: &[char] = &['\\', '<', '>', '"', '{', '}', '|', '^', '`'];

/// What a person typed, read: an address to open, or why it cannot be one, each with its own sentence on screen.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Read {
  Address(String),
  /// Nothing typed.
  Empty,
  /// `http://` to a machine that is not on a private network: said on its own, as `https://` is what fixes it.
  PlainHttp,
  /// A space, another scheme, a query or a fragment, a path that is not the dashboard's.
  NotAnAddress,
}

/// The base URL of the Nouride at `typed`, or why there is none.
pub fn read(typed: &str) -> Read {
  let text = typed.trim();
  if text.is_empty() {
    return Read::Empty;
  }
  if text.chars().count() > MAX || text.chars().any(|c| c.is_whitespace() || NEVER_IN_AN_ADDRESS.contains(&c)) {
    return Read::NotAnAddress;
  }
  let bare = !text.contains("://");
  let full = if bare { format!("https://{text}") } else { text.to_owned() };
  let scheme = full.split("://").next().unwrap_or_default().to_ascii_lowercase();
  if scheme != "http" && scheme != "https" {
    return Read::NotAnAddress;
  }
  let Ok(url) = Url::parse(&full) else { return Read::NotAnAddress };
  let Some(host) = url.host().filter(|h| !h.to_string().is_empty()) else { return Read::NotAnAddress };
  // `url` reads `127.1`, `0x7f.0.0.1` and `010.0.0.1` as a browser does, each another machine than the one typed.
  if matches!(host, Host::Ipv4(_)) && typed_host(&full) != host.to_string() {
    return Read::NotAnAddress;
  }
  let private = private(&host);
  if scheme == "http" && !private {
    return Read::PlainHttp;
  }
  let scheme = if bare && private { "http" } else { scheme.as_str() };
  let path = url.path().strip_suffix('/').unwrap_or(url.path());
  if !path.is_empty() && path != DASHBOARD_PATH {
    return Read::NotAnAddress;
  }
  if url.query().is_some() || url.fragment().is_some() {
    return Read::NotAnAddress;
  }
  // `url` refuses a port above 65535 itself, and takes 0, which no machine listens on.
  if url.port() == Some(0) {
    return Read::NotAnAddress;
  }
  // A scheme's own port (443, and 80 for http) is dropped: kept, the origin would not match the links the dashboard
  // writes. `url` dropped 443 already, as the text was parsed as https or was https.
  let own = if scheme == "http" { 80 } else { 443 };
  let port = typed_port(&url, &full).filter(|p| *p != own).map(|p| format!(":{p}")).unwrap_or_default();
  Read::Address(format!("{scheme}://{}{port}", host.to_string().to_ascii_lowercase()))
}

/// The port as typed. `url` hides the one its scheme owns, and a bare private address was parsed as https but is http.
fn typed_port(url: &Url, full: &str) -> Option<u16> {
  url.port().or_else(|| authority(full).rsplit_once(':').and_then(|(_, port)| port.parse().ok()))
}

/// What stands between the scheme and the path, without a name and password in front.
fn authority(full: &str) -> &str {
  let rest = full.split_once("://").map(|(_, rest)| rest).unwrap_or(full);
  let end = rest.find(['/', '?', '#']).unwrap_or(rest.len());
  rest[..end].rsplit_once('@').map(|(_, host)| host).unwrap_or(&rest[..end])
}

/// The host as typed, lower-cased: what `url` made of it is compared with this.
fn typed_host(full: &str) -> String {
  let authority = authority(full);
  let host = match authority.rsplit_once(':') {
    Some((host, port)) if !port.contains(']') => host,
    _ => authority,
  };
  host.to_ascii_lowercase()
}

/// Whether a host is on a private network, where `http` is taken: the same network (10/8, 172.16/12, 192.168/16), a
/// tailnet (100.64/10), this computer (127/8, `localhost`, `::1`), a name the local network gives (`.local`), and
/// IPv6's own private ranges (fc00::/7, fe80::/10).
fn private(host: &Host<&str>) -> bool {
  match host {
    Host::Ipv4(ip) => private_v4(*ip),
    Host::Ipv6(ip) => private_v6(*ip),
    Host::Domain(name) => {
      let name = name.to_ascii_lowercase();
      name == "localhost" || name.strip_suffix(".local").is_some_and(|rest| !rest.is_empty())
    }
  }
}

fn private_v4(ip: Ipv4Addr) -> bool {
  let [a, b, ..] = ip.octets();
  a == 10 || a == 127 || (a == 172 && (16..=31).contains(&b)) || (a == 192 && b == 168) || (a == 100 && (64..=127).contains(&b))
}

fn private_v6(ip: Ipv6Addr) -> bool {
  let first = ip.segments()[0];
  ip == Ipv6Addr::LOCALHOST || first & 0xfe00 == 0xfc00 || first & 0xffc0 == 0xfe80
}

/// The base URL of the Nouride at `typed`, or `None` when it cannot be one.
pub fn base(typed: &str) -> Option<String> {
  match read(typed) {
    Read::Address(base) => Some(base),
    _ => None,
  }
}

/// How an address is shown to a person, and what the field is filled with: the shortest thing they can type that reads
/// as this address again. That is the address without its scheme, unless the scheme is not the one a bare address
/// would be given (`https://` to a private address).
pub fn shown(base: &str) -> &str {
  let bare = base.split_once("://").map(|(_, rest)| rest).unwrap_or(base);
  if self::base(bare).as_deref() == Some(base) { bare } else { base }
}

/// Whether an address is opened unencrypted, which the address card says under the field as it is typed.
pub fn plain(base: &str) -> bool {
  base.starts_with("http://")
}

/// Whether what is typed so far is an address that would be opened unencrypted: the line under the field.
pub fn typed_plain(typed: &str) -> bool {
  base(typed).is_some_and(|base| plain(&base))
}

/// The dashboard at that computer: the same path as this computer's own.
pub fn dashboard(base: &str) -> String {
  format!("{base}{DASHBOARD_PATH}/")
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn an_address_typed_without_a_scheme_is_the_tunnels_over_https() {
    assert_eq!(base("nouride.example.com").as_deref(), Some("https://nouride.example.com"));
    assert_eq!(base("  nouride.example.com/  ").as_deref(), Some("https://nouride.example.com"));
    assert_eq!(base("https://nouride.example.com").as_deref(), Some("https://nouride.example.com"));
    assert_eq!(base("HTTPS://nouride.example.com/").as_deref(), Some("https://nouride.example.com"));
  }

  #[test]
  fn a_port_is_kept_and_the_dashboards_own_address_becomes_the_machine_it_is_on() {
    assert_eq!(base("https://nouride.example.com:8443").as_deref(), Some("https://nouride.example.com:8443"));
    assert_eq!(base("nouride.example.com:8443").as_deref(), Some("https://nouride.example.com:8443"));
    assert_eq!(base("https://nouride.example.com/dashboard/").as_deref(), Some("https://nouride.example.com"));
    assert_eq!(base("https://nouride.example.com/dashboard").as_deref(), Some("https://nouride.example.com"));
    assert_eq!(base("box.tail1234.ts.net").as_deref(), Some("https://box.tail1234.ts.net"));
  }

  #[test]
  fn plain_http_over_the_internet_is_refused_and_so_is_anything_that_is_not_an_address() {
    assert_eq!(base("http://nouride.example.com"), None);
    assert_eq!(base("http://203.0.113.20:18254"), None);
    assert_eq!(base("ftp://nouride.example.com"), None);
    assert_eq!(base(""), None);
    assert_eq!(base("   "), None);
    assert_eq!(base("nouride example.com"), None);
    assert_eq!(base("https://nouride.example.com/agents"), None);
    assert_eq!(base("https://nouride.example.com?token=1"), None);
    assert_eq!(base("https://nouride.example.com#/agents"), None);
    assert_eq!(base("https://"), None);
    assert_eq!(base(&format!("https://{}.example.com", "a".repeat(250))), None);
  }

  #[test]
  fn https_own_port_is_dropped_so_the_origin_matches_the_links_the_dashboard_writes() {
    assert_eq!(base("https://nouride.example.com:443").as_deref(), Some("https://nouride.example.com"));
    assert_eq!(base("nouride.example.com:443/dashboard/").as_deref(), Some("https://nouride.example.com"));
    assert_eq!(base("https://Nouride.Example.com").as_deref(), Some("https://nouride.example.com"));
  }

  #[test]
  fn each_refusal_says_why_so_the_screen_can_say_what_to_do() {
    assert_eq!(read("  "), Read::Empty);
    assert_eq!(read("http://nouride.example.com"), Read::PlainHttp);
    assert_eq!(read("HTTP://nouride.example.com"), Read::PlainHttp);
    assert_eq!(read("nouride example.com"), Read::NotAnAddress);
    assert_eq!(read("ftp://nouride.example.com"), Read::NotAnAddress);
    assert_eq!(read("nouride.example.com"), Read::Address("https://nouride.example.com".into()));
  }

  #[test]
  fn what_a_browser_would_mend_is_not_an_address() {
    assert_eq!(read("https://nouride.example.com\\dashboard"), Read::NotAnAddress);
    assert_eq!(read("nouride.example.com:99999"), Read::NotAnAddress);
  }

  #[test]
  fn an_address_is_shown_without_its_scheme() {
    assert_eq!(shown("https://nouride.example.com"), "nouride.example.com");
    assert_eq!(shown("https://nouride.example.com:8443"), "nouride.example.com:8443");
  }

  #[test]
  fn the_dashboard_is_the_same_path_as_this_computers_own() {
    assert_eq!(dashboard(&base("nouride.example.com").unwrap()), "https://nouride.example.com/dashboard/");
  }

  #[test]
  fn http_is_taken_to_a_private_address_and_a_bare_one_is_http() {
    assert_eq!(base("http://192.168.0.20:18254").as_deref(), Some("http://192.168.0.20:18254"));
    assert_eq!(base("192.168.0.20:18254").as_deref(), Some("http://192.168.0.20:18254"));
    assert_eq!(base("10.0.0.5").as_deref(), Some("http://10.0.0.5"));
    assert_eq!(base("172.16.4.1:18254").as_deref(), Some("http://172.16.4.1:18254"));
    assert_eq!(base("100.101.102.103:18254").as_deref(), Some("http://100.101.102.103:18254"));
    assert_eq!(base("localhost:18254").as_deref(), Some("http://localhost:18254"));
    assert_eq!(base("nouride.local:18254").as_deref(), Some("http://nouride.local:18254"));
    assert_eq!(base("http://[fd12:3456:789a::1]:18254").as_deref(), Some("http://[fd12:3456:789a::1]:18254"));
    assert_eq!(base("[::1]:18254").as_deref(), Some("http://[::1]:18254"));
    // https stays https when it is typed.
    assert_eq!(base("https://192.168.0.20:8443").as_deref(), Some("https://192.168.0.20:8443"));
  }

  #[test]
  fn the_ranges_end_where_they_end() {
    assert_eq!(read("http://172.15.0.1"), Read::PlainHttp);
    assert_eq!(read("http://172.32.0.1"), Read::PlainHttp);
    assert_eq!(read("http://100.63.0.1"), Read::PlainHttp);
    assert_eq!(read("http://100.128.0.1"), Read::PlainHttp);
    assert_eq!(read("http://192.169.0.1"), Read::PlainHttp);
    assert_eq!(read("http://11.0.0.1"), Read::PlainHttp);
    assert_eq!(read("http://[2001:db8::1]"), Read::PlainHttp);
    assert_eq!(read("http://[fec0::1]"), Read::PlainHttp);
    assert_eq!(read("http://nouride.local.example.com"), Read::PlainHttp);
    assert_eq!(read("http://local"), Read::PlainHttp);
    assert_eq!(read("172.15.0.1"), Read::Address("https://172.15.0.1".into()));
  }

  #[test]
  fn each_schemes_own_port_is_dropped() {
    assert_eq!(base("http://192.168.0.20:80").as_deref(), Some("http://192.168.0.20"));
    assert_eq!(base("192.168.0.20:80/dashboard/").as_deref(), Some("http://192.168.0.20"));
    assert_eq!(base("192.168.0.20:443").as_deref(), Some("http://192.168.0.20:443"));
    assert_eq!(base("https://192.168.0.20:443").as_deref(), Some("https://192.168.0.20"));
    assert_eq!(base("https://192.168.0.20:80").as_deref(), Some("https://192.168.0.20:80"));
  }

  #[test]
  fn another_spelling_of_an_ip_address_is_not_an_address() {
    for typed in ["http://127.1", "http://0x7f.0.0.1", "http://010.0.0.1", "http://2130706433", "192.168.0.20.", "192.168.0.256"] {
      assert_eq!(read(typed), Read::NotAnAddress, "{typed}");
    }
  }

  #[test]
  fn an_address_is_shown_as_the_shortest_thing_that_reads_back_as_it() {
    for (base_, short) in [
      ("http://192.168.0.20:18254", "192.168.0.20:18254"),
      ("https://192.168.0.20:8443", "https://192.168.0.20:8443"),
      ("http://nouride.local", "nouride.local"),
      ("https://nouride.example.com", "nouride.example.com"),
    ] {
      assert_eq!(shown(base_), short);
      assert_eq!(base(shown(base_)).as_deref(), Some(base_));
    }
  }

  #[test]
  fn only_an_http_address_is_said_to_be_unencrypted() {
    assert!(typed_plain("192.168.0.20:18254"));
    assert!(typed_plain(" http://nouride.local "));
    assert!(!typed_plain("https://192.168.0.20:8443"));
    assert!(!typed_plain("nouride.example.com"));
    // What is refused has its own sentence once Connect is pressed.
    assert!(!typed_plain("http://nouride.example.com"));
    assert!(!typed_plain("192.168.0"));
    assert!(!typed_plain(""));
    assert!(plain("http://192.168.0.20:18254"));
    assert!(!plain("https://192.168.0.20:8443"));
    assert!(!plain("https://nouride.example.com"));
  }
}
