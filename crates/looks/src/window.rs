//! How long the app's windows live. Nouride Home's lives while it is open: closing it destroys it, and its WebKit
//! processes with it, while the app stays in the menu bar; whatever shows it again makes it again. The dashboard's is
//! kept hidden for a while first (`DASHBOARD_KEPT_MS`), so a dashboard closed and opened again is there at once.

/// The words of Settings… in the app's menu at the top of the screen, one of the two ways to Nouride Home's window that
/// need nothing from the dashboard's page (the other is the app's name in the Window menu).
pub const MENU_SETTINGS: &str = "menu_settings";

/// The words of the Back the dashboard's window draws in its title bar over a page of Nouride's that draws no way back
/// of its own (`link_policy::window_back`): the View menu's Back, in the same word.
pub const BACK_WORDS: &str = "window_back";

/// The page the app's window is made at: Home, or the section the menu bar asked for (`index.html#/versions`). A new
/// window's screens read it on their first draw: the `screen` event that moves an open window would be sent before
/// they listen, and lost.
pub fn main_page(screen: &str) -> String {
  if screen.is_empty() || screen == "home" {
    "index.html".to_owned()
  } else {
    format!("index.html#/{screen}")
  }
}

/// Whether the app goes when it is asked to. Closing its last window asks with no exit code, and the app stays in the
/// menu bar with Nouride running; Quit (`AppHandle::exit`) asks with one, and the app goes, Nouride with it.
pub fn exits(code: Option<i32>) -> bool {
  code.is_some()
}

/// How long a closed dashboard is kept, hidden, before it is destroyed (the owner, 2026-11-28). Opened again within it,
/// it is shown as it was: the same page, nothing loaded again, which far from its Nouride is seconds. Kept longer, its
/// WebKit (70 to 200 MB on a Mac, `experiments/2026-11-16-modals-memory`) would stay for nothing.
pub const DASHBOARD_KEPT_MS: u64 = 10 * 60 * 1000;

/// The dashboard's closes, numbered, so the timer of a close destroys the window only when nothing showed it since.
#[derive(Debug, Default)]
pub struct Kept {
  last: u64,
}

impl Kept {
  pub const fn new() -> Kept {
    Kept { last: 0 }
  }

  /// The dashboard was closed, and hidden: the ticket its timer holds.
  pub fn closed(&mut self) -> u64 {
    self.last += 1;
    self.last
  }

  /// The dashboard was shown again: every close before this is answered, and its timer does nothing.
  pub fn shown(&mut self) {
    self.last += 1;
  }

  /// Whether the timer of the close that got `ticket` destroys the window now.
  pub fn expires(&self, ticket: u64) -> bool {
    self.last == ticket
  }
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn a_closed_dashboard_is_kept_ten_minutes() {
    assert_eq!(DASHBOARD_KEPT_MS, 600_000);
  }

  #[test]
  fn a_close_left_alone_destroys_the_window_when_its_time_is_up() {
    let mut kept = Kept::new();
    let ticket = kept.closed();
    assert!(kept.expires(ticket));
  }

  #[test]
  fn opened_again_in_time_the_close_before_destroys_nothing() {
    let mut kept = Kept::new();
    let first = kept.closed();
    kept.shown();
    assert!(!kept.expires(first));
    // Closed again: only the last close's timer counts, from that close.
    let second = kept.closed();
    assert!(!kept.expires(first));
    assert!(kept.expires(second));
  }

  #[test]
  fn the_window_is_made_at_home_or_at_the_section_asked_for() {
    assert_eq!(main_page("home"), "index.html");
    assert_eq!(main_page(""), "index.html");
    assert_eq!(main_page("versions"), "index.html#/versions");
    assert_eq!(main_page("settings"), "index.html#/settings");
  }

  #[test]
  fn closing_the_last_window_keeps_the_app_and_quit_ends_it() {
    assert!(!exits(None));
    assert!(exits(Some(0)));
  }
}
