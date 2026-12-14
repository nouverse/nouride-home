//! What the dashboard's window may open itself: Nouride's own pages at whichever Nouride it is showing, nothing else.
//! Every other link leaves for the browser: a sign-in page there has the person's own session, and a stranger's page
//! never runs with the dashboard's cookie. Android's `LinkPolicy`, with its tests one for one.
//!
//! The origin is a parameter since Nouride can be on another computer: this computer's loopback, or the address a
//! person was given. The rules are the same for both, and a page of the other computer is as far outside as a
//! stranger's.

use url::Url;

/// "Back to Nouride Home", which the dashboard draws in its menu and on its pages without a header when it sees
/// [`USER_AGENT_MARK`] (`commons/lib/home-app.ts` in Nouride). The same for every build.
pub const HOME: &str = "nouridehome://home";

/// Back, the chevron the dashboard draws in a phone's header. Sent only to an app whose mark says 2 or more.
pub const BACK: &str = "nouridehome://back";

/// Added to the window's user agent, so the dashboard knows it is inside the app and shows those ways back. The number
/// says which links the app catches: 2 is [`HOME`] and [`BACK`]. Raise it only with the code that catches a new link.
pub const USER_AGENT_MARK: &str = "NourideHome/2";

/// Run in the dashboard's window before its own scripts: a link that asks for a new tab is opened with `window.open`,
/// which reaches the window's new-window handler. WebKit on macOS drops a `target="_blank"` click before either
/// handler sees it, so the dashboard's sign-in buttons did nothing (`apps/desktop/tests/new-tabs.test.ts` runs it).
pub const NEW_TABS_SCRIPT: &str = include_str!("new-tabs.js");

/// Where a link the dashboard follows goes.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Link {
  /// The header's Back: what [`back`] says, a page back or, at the first page, a question.
  Back,
  /// "Back to Nouride Home": what [`leave`] says, a question before the window closes and Nouride Home comes forward.
  Leave,
  Here,
  Outside,
}

/// What one of the dashboard's two ways out of a page does in its window.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Back {
  /// A page back inside the dashboard.
  Page,
  /// The dashboard would close: "Go back to Nouride Home?" first.
  Ask,
  /// Over the cat, or while the dashboard opens: nothing to lose, so it closes with no question.
  Leave,
}

/// The header's Back and "Back to Nouride Home" are caught, never loaded, and never the same thing; Nouride's own
/// pages open here, and a frame inside a page is the page's business; anything else leaves for the browser.
pub fn link(url: &str, is_for_main_frame: bool, origin: &str) -> Link {
  if url == BACK {
    Link::Back
  } else if url == HOME {
    Link::Leave
  } else if !is_for_main_frame || in_app(url, origin) {
    Link::Here
  } else {
    Link::Outside
  }
}

/// Where a page the dashboard asks a new window for goes. A window has no tabs, so nothing opens a second one.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum NewWindow {
  /// One of Nouride's own pages: the dashboard's window follows it. A path that only redirects (the gateway's
  /// `/oauth/start`, to Google) is caught as it redirects, by [`link`], and the page on screen stays.
  Here,
  /// Anything else, a provider's sign-in above all: the browser, where the person's own session is. Android's
  /// `onCreateWindow` does the same.
  Browser,
}

pub fn new_window(url: &str, origin: &str) -> NewWindow {
  if url != "about:blank" && in_app(url, origin) { NewWindow::Here } else { NewWindow::Browser }
}

/// Whether a failed load is Nouride itself not answering, shown as the cat and Try again: the page the window was
/// opening, at that Nouride. A picture or a script that failed is the page's.
pub fn unreachable(is_for_main_frame: bool, url: &str, origin: &str) -> bool {
  is_for_main_frame && url != "about:blank" && in_app(url, origin)
}

/// Whether Back goes back a page inside the dashboard: only onto an ordinary page of Nouride's, never onto one a
/// person passes once on the way in (the sign-in, choosing their first password, the setup wizard), never out of
/// Nouride, never past the first page. Never from one of those pages either: until that step is done the dashboard
/// sends every other page back to it, so Back from the first password went to `/dashboard/`, which put the person on
/// it again. `history` is the window's, oldest first, and `current` the page on screen.
pub fn back_inside(history: &[&str], current: usize, origin: &str) -> bool {
  let Some(previous) = current.checked_sub(1).and_then(|i| history.get(i)) else { return false };
  let on_screen = history.get(current).copied().unwrap_or("about:blank");
  !passed_once(on_screen) && *previous != "about:blank" && in_app(previous, origin) && !passed_once(previous)
}

/// The header's Back: a page back when there is one ([`back_inside`]); otherwise it would close the dashboard, so it
/// asks first. Over the cat, or while the dashboard opens, it leaves with no question.
pub fn back(history: &[&str], current: usize, dashboard_shown: bool, origin: &str) -> Back {
  if !dashboard_shown {
    Back::Leave
  } else if back_inside(history, current, origin) {
    Back::Page
  } else {
    Back::Ask
  }
}

/// Whether Forward goes forward a page inside the dashboard: [`back_inside`] the other way. Only onto an ordinary page
/// of Nouride's, never onto or from one a person passes once on the way in, never out of Nouride.
pub fn forward_inside(history: &[&str], current: usize, origin: &str) -> bool {
  let Some(next) = history.get(current + 1) else { return false };
  let on_screen = history.get(current).copied().unwrap_or("about:blank");
  !passed_once(on_screen) && *next != "about:blank" && in_app(next, origin) && !passed_once(next)
}

/// Which of Back and Forward the app's own controls offer (the View menu's two items with their shortcuts, a mouse's
/// two side buttons): what a control that is offered does is [`back`], and a page forward.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct Ways {
  pub back: bool,
  pub forward: bool,
}

/// Neither while another window is in front: Nouride Home's own pages are siblings, with no Back between them. With
/// the dashboard's window in front Back is always offered, as it always does something ([`back`]: a page back, the
/// question before the dashboard closes, or closing it from over the cat). Forward only when there is a page of
/// Nouride's to go forward to, which there is after a Back.
pub fn ways(dashboard_in_front: bool, history: &[&str], current: usize, dashboard_shown: bool, origin: &str) -> Ways {
  if !dashboard_in_front {
    return Ways::default();
  }
  Ways { back: true, forward: dashboard_shown && forward_inside(history, current, origin) }
}

/// One of the two ways through the dashboard's pages.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Way {
  Back,
  Forward,
}

/// Which way a mouse's side button goes, by the number the system gives the button: 0 to 2 are the left, the right
/// and the wheel; 3 is the side button nearer the hand, Back in every browser, and 4 the one in front of it, Forward.
pub fn side_button(number: i64) -> Option<Way> {
  match number {
    3 => Some(Way::Back),
    4 => Some(Way::Forward),
    _ => None,
  }
}

/// How long after the app itself asked for one of its own pages in the dashboard's window (the cat while it opens, the
/// cat that says Nouride is not answering) a load of one is the app's.
pub const OWN_PAGE_ASKED_MS: u64 = 10_000;

/// Whether a load of one of the app's own pages in the dashboard's window goes through. Those pages stay in the
/// window's history behind the dashboard, where the two-finger swipe, which is WebKit's own and asks no rule here,
/// would go back onto them: the cat that says "Opening" with nothing left to open. A load the app asked for a moment
/// ago is the app's; any other is the history walked onto the page, and is refused, which leaves the dashboard on
/// screen. `asked` is when the app last asked for one, `now` the same clock.
pub fn own_page_loads(asked: Option<u64>, now: u64) -> bool {
  asked.is_some_and(|asked| now.saturating_sub(asked) <= OWN_PAGE_ASKED_MS)
}

/// The dashboard's router answers under this path (its `basepath`): every page of it draws a way out of its own.
const DASHBOARD_PATH: &str = "/dashboard";

/// Whether the window draws a Back of its own, in its title bar: the page on screen is Nouride's but none of the
/// dashboard's, so nothing on it leads back (a file opened as it is: a PDF in WebKit's own viewer, a picture, a log).
/// The dashboard's own pages, the app's own (the cat) and a blank page draw none.
pub fn window_back(url: &str, origin: &str) -> bool {
  if url == "about:blank" || !in_app(url, origin) {
    return false;
  }
  let Ok(page) = Url::parse(url) else { return false };
  let path = page.path();
  path != DASHBOARD_PATH && !path.starts_with(&format!("{DASHBOARD_PATH}/"))
}

/// What the window's own Back is told as the page changes: shown or hidden, and nothing when it was last told the
/// same. `told` is what it was last told, and nothing for a new window, whose first page therefore always tells it:
/// left as it was made, it stood over the dashboard's own pages.
pub fn window_back_change(told: Option<bool>, wanted: bool) -> Option<bool> {
  (told != Some(wanted)).then_some(wanted)
}

/// "Back to Nouride Home": it asks first whatever the page, the first one included, since leaving loses the page a
/// person is on. Over the cat, or while the dashboard opens, it leaves with no question. Never a page back.
pub fn leave(dashboard_shown: bool) -> Back {
  if dashboard_shown { Back::Ask } else { Back::Leave }
}

const ONCE: &[&str] = &["/login", "/welcome", "/setup", "/oauth"];

/// A dashboard page a person goes through once (`redirectFor` in the dashboard's `session.ts` sends them there).
pub fn passed_once(url: &str) -> bool {
  let Ok(parsed) = Url::parse(url) else { return true };
  let path = parsed.path();
  let page = path.strip_prefix("/dashboard").unwrap_or(path).trim_end_matches('/');
  ONCE.iter().any(|once| page == *once || page.starts_with(&format!("{once}/")))
}

/// Whether `url` is a page of the Nouride at `origin`: that computer's own name, port and scheme. This computer's own
/// Nouride answers over http and one reached through a tunnel over https, and a page served the other way on the same
/// name and port is not that dashboard. `localhost` is the loopback under another name, and nothing else is.
pub fn in_app(url: &str, origin: &str) -> bool {
  if url == "about:blank" {
    return true;
  }
  let (Ok(page), Ok(here)) = (Url::parse(url), Url::parse(origin)) else { return false };
  if !page.scheme().eq_ignore_ascii_case(here.scheme()) {
    return false;
  }
  let (Some(host), Some(ours)) = (page.host_str(), here.host_str()) else { return false };
  if host != ours && !(ours == "127.0.0.1" && host == "localhost") {
    return false;
  }
  page.port_or_known_default() == here.port_or_known_default()
}

#[cfg(test)]
mod tests {
  use super::*;

  const ORIGIN: &str = "http://127.0.0.1:18264";
  const DASHBOARD: &str = "http://127.0.0.1:18264/dashboard/";

  fn page(path: &str) -> String {
    format!("{ORIGIN}/dashboard/{path}")
  }

  #[test]
  fn back_goes_to_the_dashboard_page_before_as_a_browser_does() {
    let (a, b) = (page("agents"), page("agents/nouva"));
    let history = [DASHBOARD, &a, &b];
    assert!(back_inside(&history, 2, ORIGIN));
    assert!(back_inside(&history, 1, ORIGIN));
  }

  #[test]
  fn never_a_page_back_from_the_first_password_which_the_page_before_sends_the_person_back_to() {
    let welcome = page("welcome");
    assert!(!back_inside(&[DASHBOARD, &welcome], 1, ORIGIN));
    assert_eq!(back(&[DASHBOARD, &welcome], 1, true, ORIGIN), Back::Ask);
    let (agents, login) = (page("agents"), page("login?next=%2Fagents"));
    assert!(!back_inside(&[&agents, &login], 1, ORIGIN));
  }

  #[test]
  fn from_the_first_page_back_leaves_for_the_app() {
    assert!(!back_inside(&[DASHBOARD], 0, ORIGIN));
    assert!(!back_inside(&["about:blank", DASHBOARD], 1, ORIGIN));
  }

  #[test]
  fn never_back_onto_the_sign_in_the_first_password_or_the_setup_wizard() {
    for once in ["login", "login?next=%2Fagents", "welcome", "setup", "oauth/mcp/callback?code=x"] {
      let p = page(once);
      assert!(!back_inside(&[&p, DASHBOARD], 1, ORIGIN), "{once}");
    }
    let guide = page("setupguide");
    assert!(back_inside(&[&guide, DASHBOARD], 1, ORIGIN));
  }

  #[test]
  fn never_out_of_nouride() {
    assert!(!back_inside(&["https://accounts.google.com/o/oauth2", DASHBOARD], 1, ORIGIN));
  }

  #[test]
  fn back_that_would_close_the_dashboard_asks_first_and_one_that_goes_back_a_page_does_not() {
    let agents = page("agents");
    assert_eq!(back(&[DASHBOARD, &agents], 1, true, ORIGIN), Back::Page);
    assert_eq!(back(&[DASHBOARD], 0, true, ORIGIN), Back::Ask);
    let setup = page("setup");
    assert_eq!(back(&[&setup, DASHBOARD], 1, true, ORIGIN), Back::Ask);
  }

  #[test]
  fn forward_goes_to_the_dashboard_page_after_as_a_browser_does() {
    let (a, b) = (page("agents"), page("agents/nouva"));
    let history = [DASHBOARD, &a, &b];
    assert!(forward_inside(&history, 0, ORIGIN));
    assert!(forward_inside(&history, 1, ORIGIN));
    // Nothing after the last page.
    assert!(!forward_inside(&history, 2, ORIGIN));
    assert!(!forward_inside(&[], 0, ORIGIN));
  }

  #[test]
  fn never_forward_onto_or_from_a_page_passed_once_nor_out_of_nouride() {
    for once in ["login", "welcome", "setup", "oauth/mcp/callback?code=x"] {
      let p = page(once);
      assert!(!forward_inside(&[DASHBOARD, &p], 0, ORIGIN), "onto {once}");
      assert!(!forward_inside(&[&p, DASHBOARD], 0, ORIGIN), "from {once}");
    }
    assert!(!forward_inside(&[DASHBOARD, "https://accounts.google.com/o/oauth2"], 0, ORIGIN));
    assert!(!forward_inside(&[DASHBOARD, "about:blank"], 0, ORIGIN));
    assert!(!forward_inside(&[DASHBOARD, "tauri://localhost/index.html#/unreachable"], 0, ORIGIN));
  }

  #[test]
  fn back_is_offered_whenever_the_dashboard_is_in_front_and_forward_only_after_a_back() {
    let agents = page("agents");
    let history = [DASHBOARD, agents.as_str()];
    // On the last page: Back a page, nothing forward.
    assert_eq!(ways(true, &history, 1, true, ORIGIN), Ways { back: true, forward: false });
    // After a Back: the first page, where Back asks before the dashboard closes, and Forward returns.
    assert_eq!(ways(true, &history, 0, true, ORIGIN), Ways { back: true, forward: true });
    assert_eq!(back(&history, 0, true, ORIGIN), Back::Ask);
    // Over the cat Back closes the window with no question, and nothing of the dashboard is there to go forward in.
    assert_eq!(ways(true, &history, 0, false, ORIGIN), Ways { back: true, forward: false });
  }

  #[test]
  fn neither_is_offered_while_another_window_is_in_front() {
    let agents = page("agents");
    assert_eq!(ways(false, &[DASHBOARD, &agents], 0, true, ORIGIN), Ways { back: false, forward: false });
    assert_eq!(ways(false, &[], 0, false, ORIGIN), Ways::default());
  }

  #[test]
  fn a_mouses_side_buttons_are_back_and_forward_and_its_other_buttons_are_not() {
    assert_eq!(side_button(3), Some(Way::Back));
    assert_eq!(side_button(4), Some(Way::Forward));
    for other in [0, 1, 2, 5, -1] {
      assert_eq!(side_button(other), None, "{other}");
    }
  }

  #[test]
  fn the_apps_own_page_loads_only_when_the_app_just_asked_for_it() {
    // The app asked a moment ago: the cat while the dashboard opens, or the cat that says it is not answering.
    assert!(own_page_loads(Some(1_000), 1_000));
    assert!(own_page_loads(Some(1_000), 1_000 + OWN_PAGE_ASKED_MS));
    // Long after: the swipe walked the history back onto it.
    assert!(!own_page_loads(Some(1_000), 1_001 + OWN_PAGE_ASKED_MS));
    assert!(!own_page_loads(None, 1_000));
    // A clock that went back is not "long after".
    assert!(own_page_loads(Some(5_000), 1_000));
  }

  #[test]
  fn a_file_of_nouride_filling_the_window_gets_the_windows_own_back_and_a_dashboard_page_does_not() {
    // What the dashboard opened as it is: WebKit's PDF view, a picture, a log, at Nouride's own address.
    for file in ["/api/files/raw?path=report.pdf", "/files/cat.png", "/api/system/logs/nouride.log", "/dashboardish.pdf"] {
      assert!(window_back(&format!("{ORIGIN}{file}"), ORIGIN), "{file}");
    }
    assert!(window_back("http://localhost:18264/files/cat.png", ORIGIN));
    assert!(window_back("https://nouride.example.com/api/files/raw?path=a.pdf", "https://nouride.example.com"));
    // The dashboard's own pages draw their own way out, its preview page among them.
    for path in ["/dashboard", "/dashboard/", "/dashboard/agents", "/dashboard/view?src=%2Fpreview%2Fx&name=a.html", "/dashboard/login"] {
      assert!(!window_back(&format!("{ORIGIN}{path}"), ORIGIN), "{path}");
    }
    // The app's own pages, a blank page and anything not Nouride's draw none.
    for other in ["tauri://localhost/index.html#/unreachable", "about:blank", "https://example.com/a.pdf", "http://127.0.0.1:18254/a.pdf", "not a url"] {
      assert!(!window_back(other, ORIGIN), "{other}");
    }
  }

  #[test]
  fn a_new_windows_back_is_always_told_by_its_first_page_and_then_only_when_it_changes() {
    // A new window opening on a dashboard page: hidden is said, not assumed.
    assert_eq!(window_back_change(None, false), Some(false));
    assert_eq!(window_back_change(None, true), Some(true));
    assert_eq!(window_back_change(Some(false), false), None);
    assert_eq!(window_back_change(Some(true), true), None);
    assert_eq!(window_back_change(Some(false), true), Some(true));
    assert_eq!(window_back_change(Some(true), false), Some(false));
  }

  #[test]
  fn the_windows_own_back_is_the_menus_back_a_page_back_to_the_dashboard() {
    let (chat, pdf) = (page("chat/nouva"), format!("{ORIGIN}/api/files/raw?path=report.pdf"));
    assert_eq!(back(&[DASHBOARD, &chat, &pdf], 2, true, ORIGIN), Back::Page);
    // A file that was the window's first page: Back would close the dashboard, so it asks first.
    assert_eq!(back(&[&pdf], 0, true, ORIGIN), Back::Ask);
  }

  #[test]
  fn over_the_cat_or_while_it_opens_back_leaves_without_asking() {
    let agents = page("agents");
    assert_eq!(back(&[DASHBOARD, &agents], 1, false, ORIGIN), Back::Leave);
    assert_eq!(back(&[DASHBOARD], 0, false, ORIGIN), Back::Leave);
  }

  #[test]
  fn the_headers_back_is_the_systems_back_and_the_mark_says_the_app_catches_it() {
    assert_eq!(link(BACK, true, ORIGIN), Link::Back);
    // The dashboard sends `nouridehome://back` only to an app that says 2 or more.
    assert_eq!(USER_AGENT_MARK, "NourideHome/2");
  }

  #[test]
  fn back_to_nouride_home_is_never_the_headers_back() {
    assert_eq!(link(HOME, true, ORIGIN), Link::Leave);
    assert_eq!(link(HOME, true, "https://nouride.example.com"), Link::Leave);
  }

  #[test]
  fn back_to_nouride_home_asks_on_a_deeper_page_where_back_goes_a_page_back_and_on_the_first_page() {
    let agents = page("agents");
    assert_eq!(back(&[DASHBOARD, &agents], 1, true, ORIGIN), Back::Page);
    assert_eq!(leave(true), Back::Ask);
    assert_eq!(back(&[DASHBOARD], 0, true, ORIGIN), Back::Ask);
    assert_eq!(leave(true), Back::Ask);
  }

  #[test]
  fn over_the_cat_or_while_it_opens_back_to_nouride_home_leaves_without_asking() {
    assert_eq!(leave(false), Back::Leave);
  }

  #[test]
  fn the_other_machines_pages_open_here_and_this_computers_own_are_outside() {
    let remote = "https://nouride.example.com";
    assert_eq!(link(&format!("{remote}/dashboard/agents"), true, remote), Link::Here);
    assert_eq!(link(DASHBOARD, true, remote), Link::Outside);
    assert!(in_app(&format!("{remote}/dashboard/"), remote));
    assert!(!in_app("https://elsewhere.example.com/dashboard/", remote));
    assert!(!in_app("https://nouride.example.com:8443/dashboard/", remote));
    let (first, agents) = (format!("{remote}/dashboard/"), format!("{remote}/dashboard/agents"));
    assert!(back_inside(&[&first, &agents], 1, remote));
    assert!(!back_inside(&[&first], 0, remote));
    assert_eq!(back(&[&first], 0, true, remote), Back::Ask);
  }

  #[test]
  fn nourides_pages_open_here_and_anything_else_outside() {
    assert_eq!(link(&page("agents"), true, ORIGIN), Link::Here);
    assert_eq!(link("https://accounts.google.com/o/oauth2", true, ORIGIN), Link::Outside);
    assert_eq!(link("https://www.youtube.com/embed/x", false, ORIGIN), Link::Here);
  }

  #[test]
  fn a_sign_in_asking_for_a_new_window_goes_to_the_browser() {
    // Each sign-in on the dashboard's Provider step, as the gateway answers it: ChatGPT's and Claude's go straight to
    // the provider, GitHub Copilot's device page too, Google Gemini's through the gateway's own redirect.
    for url in [
      "https://auth.openai.com/oauth/authorize?client_id=x&redirect_uri=http%3A%2F%2Flocalhost%3A1455%2Fauth%2Fcallback",
      "https://claude.ai/oauth/authorize?code=true&client_id=x",
      "https://github.com/login/device",
      "https://accounts.google.com/o/oauth2/v2/auth?client_id=x",
    ] {
      assert_eq!(new_window(url, ORIGIN), NewWindow::Browser, "{url}");
    }
    assert_eq!(new_window("about:blank", ORIGIN), NewWindow::Browser);
  }

  #[test]
  fn nourides_own_page_in_a_new_window_stays_and_its_redirect_to_google_leaves() {
    let start = format!("{ORIGIN}/llm-gateway/oauth/start");
    assert_eq!(new_window(&start, ORIGIN), NewWindow::Here);
    assert_eq!(link(&start, true, ORIGIN), Link::Here);
    assert_eq!(link("https://accounts.google.com/o/oauth2/v2/auth?client_id=x", true, ORIGIN), Link::Outside);
  }

  #[test]
  fn the_new_tabs_script_opens_with_window_open_and_leaves_ordinary_links_alone() {
    assert!(NEW_TABS_SCRIPT.contains("window.open(a.href, \"_blank\", \"noopener\")"));
    assert!(NEW_TABS_SCRIPT.contains("_self: true"));
  }

  #[test]
  fn localhost_is_the_loopback_and_the_other_builds_port_is_another_nouride() {
    assert!(in_app("http://localhost:18264/dashboard/", ORIGIN));
    assert!(!in_app("http://127.0.0.1:18254/dashboard/", ORIGIN));
    assert!(!in_app("https://127.0.0.1:18264/dashboard/", ORIGIN));
  }

  #[test]
  fn only_a_main_frame_failing_at_nourides_origin_is_nouride_not_answering() {
    assert!(unreachable(true, DASHBOARD, ORIGIN));
    assert!(!unreachable(false, DASHBOARD, ORIGIN));
    assert!(!unreachable(true, "about:blank", ORIGIN));
    assert!(!unreachable(true, "https://fonts.example.com/x.woff2", ORIGIN));
  }
}
