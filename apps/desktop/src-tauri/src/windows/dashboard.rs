//! The dashboard in a window of the app: always signed in on this computer's own Nouride, with the app's device token
//! (`daemon::device_sign_in`), on opening and whenever the dashboard reaches its sign-in page; its own login elsewhere; its user agent marked so the dashboard draws its two ways out of a page; `link_policy` deciding what stays,
//! what the header's Back does and that "Back to Nouride Home" asks first, in a sheet on this window;
//! Back and Forward from the View menu, their shortcuts and a mouse's side buttons, by the same rules, and the
//! two-finger swipe, which is WebKit's own, and a Back in its title bar over a page of Nouride's that draws none
//! (`title_back`);
//! a file dropped on it handed to the page, as a browser does;
//! a file it downloads kept in Downloads as `downloads` says, with a line at the foot of the page. Closed, it is hidden
//! and kept for `looks::window::DASHBOARD_KEPT_MS`, then destroyed.

use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use daemon::device_sign_in::{self, Outcome};
use downloads::{Part, Pending, Source, LINE_SCRIPT};
use link_policy::{Back, Link, NewWindow, Ways, NEW_TABS_SCRIPT, USER_AGENT_MARK};
use looks::window::{Kept, DASHBOARD_KEPT_MS};
use shared::{Reply, Where};
use tauri::webview::{Cookie, DownloadEvent, NewWindowResponse};
use tauri::{AppHandle, Manager, Webview, WebviewUrl, WebviewWindow, WebviewWindowBuilder, WindowEvent};
use tauri_plugin_dialog::{DialogExt, MessageDialogButtons};
use tauri_plugin_opener::OpenerExt;
use url::Url;

use crate::applog;
use crate::state::App;
use crate::windows::{self, history, title_back};

pub const LABEL: &str = "dashboard";

/// The question is on the window: a second one is never put over it.
static ASKING: AtomicBool = AtomicBool::new(false);

/// When the last round from the sign-in page, or the last on opening that gave up, started (`device_sign_in::again`).
static LAST_ROUND: Mutex<Option<u64>> = Mutex::new(None);
/// The next load of the sign-in page is let through: a round from it gave up, and the page is what is left.
static SHOW_SIGN_IN: AtomicBool = AtomicBool::new(false);

/// The window's closes, so a hidden dashboard is destroyed only when nothing showed it since (`looks::window::Kept`).
static KEPT: Mutex<Kept> = Mutex::new(Kept::new());

/// When the app last asked for one of its own pages in this window (`link_policy::own_page_loads`).
static OWN_ASKED: Mutex<Option<u64>> = Mutex::new(None);

/// One thread follows what Back and Forward can do while the window lives (`follow_ways`).
static FOLLOWING: AtomicBool = AtomicBool::new(false);

/// The app is about to load one of its own pages in this window: the cat while it opens, or the cat that says Nouride
/// is not answering.
fn asks_own_page() {
  *OWN_ASKED.lock().unwrap_or_else(|e| e.into_inner()) = Some(applog::now_ms());
}

/// WebKit's own user agent on a Mac, with the app's mark: the dashboard reads `NourideHome/`.
fn user_agent() -> String {
  format!("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) {USER_AGENT_MARK}")
}

/// The app's own pages in this window (the "isn't answering" page) are allowed; they are not Nouride's.
fn own_page(url: &Url) -> bool {
  matches!(url.scheme(), "tauri") || url.host_str() == Some("tauri.localhost")
}

/// Sends a page to the person's default browser. The app's log names its host only: a sign-in's address carries its
/// state. A Dev build under an e2e run (`<data>/e2e/no-browser`) logs it and opens nothing, as the browser is on the
/// person's screen.
fn to_browser(handle: &AppHandle, app: &App, url: &Url, what: &str) {
  let host = url.host_str().unwrap_or("");
  #[cfg(feature = "dev")]
  if app.layout.data.join("e2e/no-browser").exists() {
    applog::write(&app.layout.app_log(), &format!("{what} would go to the browser: {host} (e2e, no browser)"));
    return;
  }
  match handle.opener().open_url(url.as_str(), None::<&str>) {
    Ok(()) => applog::write(&app.layout.app_log(), &format!("{what} went to the browser: {host}")),
    Err(e) => applog::write(&app.layout.app_log(), &format!("{what} could not open the browser ({host}): {e}")),
  }
}

/// Opens the dashboard, or the cat and Try again when Nouride does not answer. A dashboard already on screen, or closed
/// and still kept, is brought forward as it is, at the page the person was on, when it is the Nouride the app opens
/// now. Nouride Home's window closes: the dashboard's "Back to Nouride Home" is the way to it, and closing the dashboard
/// leaves no window behind. Another computer's dashboard opens with no question first unless that computer was last
/// seen down (`place::remote_reply::asks_first`). Blocking: never on the main thread.
pub fn open(handle: &AppHandle, app: &Arc<App>) {
  let (url, origin) = app.dashboard();
  if let Some(window) = handle.get_webview_window(LABEL) {
    // Kept from another place (Nouride here, then another computer's), it is loaded again for the place it is now.
    if window.url().is_ok_and(|shown| !own_page(&shown) && matches!(link_policy::link(shown.as_str(), true, &origin), Link::Here)) {
      come_forward(handle, &window);
      return;
    }
  }
  let remote = app.where_() == Some(Where::Remote);
  let reachable = if remote {
    let last = app.inner.lock().unwrap().remote_reply;
    if place::remote_reply::asks_first(last) {
      crate::poller::check_remote(app);
      app.inner.lock().unwrap().remote_reply != Some(Reply::Down)
    } else {
      applog::write(&app.layout.app_log(), &format!("the other computer's dashboard opens with no check first (last seen: {last:?})"));
      true
    }
  } else {
    crate::poller::fetch(&app.build.health_url()).nouride_answered()
  };
  let window = match handle.get_webview_window(LABEL) {
    Some(w) => w,
    None => match build(handle, app) {
      Ok(w) => w,
      Err(e) => {
        applog::write(&app.layout.app_log(), &format!("dashboard window: {e}"));
        return;
      }
    },
  };
  windows::apply_appearance(handle, app.appearance());
  if !reachable {
    asks_own_page();
    let _ = window.navigate(Url::parse("tauri://localhost/index.html#/unreachable").expect("a fixed URL"));
  } else {
    if !remote && app.ours() {
      let started = applog::now_ms();
      // Given up after an answer: the sign-in page it leaves is not tried again at once (`device_sign_in::again`). Not
      // after none (Nouride still starting), so the round after Try again can sign in.
      if sign_in(app, &window).is_err_and(device_sign_in::gave_up_counts) {
        *LAST_ROUND.lock().unwrap_or_else(|e| e.into_inner()) = Some(started);
      }
    }
    if let Ok(target) = Url::parse(&url) {
      let _ = window.navigate(target);
    }
  }
  come_forward(handle, &window);
}

fn come_forward(handle: &AppHandle, window: &WebviewWindow) {
  KEPT.lock().unwrap_or_else(|e| e.into_inner()).shown();
  let _ = window.unminimize();
  let _ = window.show();
  let _ = window.set_focus();
  if let Some(home) = handle.get_webview_window(windows::main::LABEL) {
    let _ = home.close();
  }
}

/// Made each time it is opened after it was destroyed, a while after a close (`hide_kept`), with its WebKit processes
/// (`open` signs in again). It may stay open across a change of place, so which Nouride
/// is "here" is read at each navigation, never kept from when the window was made: kept, the other computer's
/// dashboard went to the browser.
fn build(handle: &AppHandle, app: &Arc<App>) -> tauri::Result<WebviewWindow> {
  let nav_handle = handle.clone();
  let nav_app = app.clone();
  let new_handle = handle.clone();
  let new_app = app.clone();
  let download_handle = handle.clone();
  let download_app = app.clone();
  // A window closed under its question never hears the answer.
  ASKING.store(false, Ordering::SeqCst);
  // Each download's file, from its request to its end: on macOS the end does not say where the file went.
  let pending: Arc<Mutex<Pending>> = Arc::default();
  let (close_handle, close_app) = (handle.clone(), app.clone());
  let load_app = app.clone();
  asks_own_page();
  let window = WebviewWindowBuilder::new(handle, LABEL, WebviewUrl::App("index.html#/opening".into()))
    .title(crate::words::t("dashboard_title"))
    .inner_size(1200.0, 800.0)
    .min_inner_size(720.0, 520.0)
    .user_agent(&user_agent())
    // A file dragged onto the window goes to the page, as in a browser, so a chat attaches it. Tauri's own handler,
    // on by default, answers the drag itself and WebKit never passes it on: the page heard no `dragover` or `drop`.
    .disable_drag_drop_handler()
    // WebKit drops a click on a `target="_blank"` link before either handler below sees it: this makes it a
    // `window.open`, which `on_new_window` does see.
    .initialization_script(NEW_TABS_SCRIPT)
    .initialization_script(LINE_SCRIPT)
    // The dashboard reaches its sign-in page inside the page, which this handler never sees: the script makes it a load.
    .initialization_script(&device_sign_in::watch_script(&app.build.origin()))
    .on_navigation(move |url| {
      if url.as_str() == "about:blank" {
        return true;
      }
      // The app's own page: let in when the app just asked for it, refused when the swipe walked the history back
      // onto it, which would leave the cat that says "Opening" on screen with nothing left to open.
      if own_page(url) {
        let asked = *OWN_ASKED.lock().unwrap_or_else(|e| e.into_inner());
        let loads = link_policy::own_page_loads(asked, applog::now_ms());
        if !loads {
          applog::write(&nav_app.layout.app_log(), "the history walked back onto the app's own page: refused");
        }
        return loads;
      }
      if local(&nav_app) && device_sign_in::sign_in_page(url.as_str(), &nav_app.build.origin()) {
        return sign_in_again(&nav_handle, &nav_app, url);
      }
      match link_policy::link(url.as_str(), true, &nav_app.dashboard().1) {
        Link::Here => true,
        Link::Back => {
          way_out(&nav_handle, &nav_app, link_policy::back);
          false
        }
        Link::Leave => {
          way_out(&nav_handle, &nav_app, |_, _, shown, _| link_policy::leave(shown));
          false
        }
        Link::Outside => {
          to_browser(&nav_handle, &nav_app, url, "a link outside Nouride");
          false
        }
      }
    })
    // A file opened as it is draws no way back: the window's own comes up over it as it loads, not a second later.
    .on_page_load(move |window, _| {
      let app = load_app.clone();
      std::thread::spawn(move || title_back::follow(&window, &app.dashboard().1));
    })
    // A page asked for in a new window: Nouride's own opens here (a redirect out of it is caught above), anything
    // else in the browser. No second window is ever made.
    .on_new_window(move |url, _features| {
      match link_policy::new_window(url.as_str(), &new_app.dashboard().1) {
        NewWindow::Here => {
          applog::write(&new_app.layout.app_log(), &format!("a new window for Nouride's own {} opens in its window", url.path()));
          if let Some(w) = new_handle.get_webview_window(LABEL) {
            let _ = w.navigate(url);
          }
        }
        NewWindow::Browser => to_browser(&new_handle, &new_app, &url, "a new window's page"),
      }
      NewWindowResponse::Deny
    })
    // A file the dashboard downloads (System > Files, an attachment, "Download all"'s blob): Nouride's own goes to
    // Downloads under its own name, a second copy numbered; another machine's goes to the browser, so the dashboard's
    // session never goes with it.
    .on_download(move |webview, event| match event {
      DownloadEvent::Requested { url, destination } => {
        match downloads::source(url.as_str(), &download_app.dashboard().1) {
          Source::Save => {
            let target = keep_in_downloads(destination.as_path());
            let name = target.file_name().and_then(|n| n.to_str()).unwrap_or(downloads::FALLBACK).to_owned();
            *destination = target.clone();
            line(&webview, "download_started", &name);
            pending.lock().unwrap_or_else(|e| e.into_inner()).start(url.as_str(), target);
            true
          }
          Source::Outside => {
            to_browser(&download_handle, &download_app, &url, "a download outside Nouride");
            false
          }
          Source::Refused => {
            applog::write(&download_app.layout.app_log(), &format!("a download refused: {} address", url.scheme()));
            false
          }
        }
      }
      // A download that failed is taken back out of Downloads (`downloads::Pending`): half a file under its own name
      // looks whole.
      DownloadEvent::Finished { url, success, .. } => {
        let ended = pending.lock().unwrap_or_else(|e| e.into_inner()).end(url.as_str(), success);
        line(&webview, if success { "download_saved" } else { "download_failed" }, &ended.name);
        let said = match &ended.part {
          Part::Kept => "a download was kept".to_owned(),
          Part::Removed => "a download failed, and what it wrote was removed".to_owned(),
          Part::NothingWritten => "a download failed before writing anything".to_owned(),
          Part::LeftOverlapping => "a download failed while another of its address was under way: both files left".to_owned(),
          Part::NotRemoved(why) => format!("a download failed, and what it wrote could not be removed: {why}"),
        };
        applog::write(&download_app.layout.app_log(), &said);
        true
      }
      _ => true,
    })
    .build()?;
  let _ = window.with_webview(|webview| history::allow_swipe(&webview));
  title_back::install(&window);
  // Its close button, "Back to Nouride Home"'s Go back and the e2e hook all close it: it is hidden instead, and kept.
  window.on_window_event(move |event| match event {
    WindowEvent::CloseRequested { api, .. } => {
      api.prevent_close();
      hide_kept(&close_handle, &close_app);
    }
    // The View menu's Back and Forward are this window's: offered as it comes forward, greyed as it goes.
    WindowEvent::Focused(_) => crate::app_menu::refresh(&close_handle),
    _ => {}
  });
  follow_ways(handle);
  Ok(window)
}

/// Whether the dashboard itself is on screen in the window, not the cat or the page that says it is opening, which
/// are the app's own pages there.
fn dashboard_shown(window: &WebviewWindow) -> bool {
  window.url().is_ok_and(|url| !own_page(&url) && url.as_str() != "about:blank")
}

/// What Back and Forward can do now (`link_policy::ways`), handed to `then` on the main thread, where the window's
/// history is read. Neither with no window, or with another one in front.
pub fn ways(handle: &AppHandle, app: &Arc<App>, then: impl FnOnce(Ways) + Send + 'static) {
  let Some(window) = handle.get_webview_window(LABEL) else { return then(Ways::default()) };
  let in_front = window.is_visible().unwrap_or(false) && window.is_focused().unwrap_or(false);
  if !in_front {
    return then(Ways::default());
  }
  let shown = dashboard_shown(&window);
  let app = app.clone();
  let _ = window.with_webview(move |webview| {
    let (pages, current) = history::read(&webview);
    let pages: Vec<&str> = pages.iter().map(String::as_str).collect();
    then(link_policy::ways(true, &pages, current, shown, &app.dashboard().1));
  });
}

/// The dashboard moves between its pages by itself (its router), which no handler here hears, and the swipe pages
/// back with no word to the app: so while the window lives, what Back and Forward can do is read again every second
/// and the View menu follows it, and so does the title bar's Back. Reading the history is a call into WebKit on the
/// main thread, nothing more.
fn follow_ways(handle: &AppHandle) {
  if FOLLOWING.swap(true, Ordering::SeqCst) {
    return;
  }
  let h = handle.clone();
  std::thread::spawn(move || {
    loop {
      std::thread::sleep(Duration::from_secs(1));
      crate::app_menu::refresh(&h);
      let (Some(window), Some(app)) = (h.get_webview_window(LABEL), h.try_state::<Arc<App>>()) else { break };
      title_back::follow(&window, &app.dashboard().1);
    }
    FOLLOWING.store(false, Ordering::SeqCst);
  });
}

/// Back, from the View menu, its shortcut or a mouse's side button: the header's Back (`link_policy::back`), a page
/// back, and at the first page the question before the dashboard closes.
pub fn back(handle: &AppHandle, app: &Arc<App>) {
  way_out(handle, app, link_policy::back);
}

/// Forward, from the View menu, its shortcut or a mouse's side button: a page forward when there is one of Nouride's
/// to go to (`link_policy::forward_inside`), nothing otherwise.
pub fn forward(handle: &AppHandle, app: &Arc<App>) {
  let (h, app) = (handle.clone(), app.clone());
  std::thread::spawn(move || {
    let Some(window) = h.get_webview_window(LABEL) else { return };
    let shown = dashboard_shown(&window);
    let _ = window.with_webview(move |webview| {
      let (pages, current) = history::read(&webview);
      let pages: Vec<&str> = pages.iter().map(String::as_str).collect();
      if shown && link_policy::forward_inside(&pages, current, &app.dashboard().1) {
        history::go_forward(&webview);
      }
    });
    crate::app_menu::refresh(&h);
  });
}

/// The dashboard closed: hidden, as it is, and destroyed once `DASHBOARD_KEPT_MS` passed with nothing showing it again.
fn hide_kept(handle: &AppHandle, app: &Arc<App>) {
  let Some(window) = handle.get_webview_window(LABEL) else { return };
  let _ = window.hide();
  let ticket = KEPT.lock().unwrap_or_else(|e| e.into_inner()).closed();
  let kept = kept_ms(app);
  applog::write(&app.layout.app_log(), &format!("the dashboard's window is hidden, kept for {} s", kept / 1000));
  let (h, app) = (handle.clone(), app.clone());
  std::thread::spawn(move || {
    std::thread::sleep(Duration::from_millis(kept));
    if !KEPT.lock().unwrap_or_else(|e| e.into_inner()).expires(ticket) {
      return;
    }
    if let Some(w) = h.get_webview_window(LABEL) {
      if !w.is_visible().unwrap_or(true) {
        let _ = w.destroy();
        applog::write(&app.layout.app_log(), "the dashboard's window was hidden long enough: destroyed");
      }
    }
  });
}

/// `DASHBOARD_KEPT_MS`; a Dev build under an e2e run may shorten it (`<data>/e2e/dashboard-kept-ms`), so the end of the
/// time can be seen without waiting ten minutes.
fn kept_ms(app: &App) -> u64 {
  #[cfg(feature = "dev")]
  if let Some(ms) = std::fs::read_to_string(app.layout.data.join("e2e/dashboard-kept-ms")).ok().and_then(|s| s.trim().parse().ok()) {
    return ms;
  }
  #[cfg(not(feature = "dev"))]
  let _ = app;
  DASHBOARD_KEPT_MS
}

/// One of the dashboard's two ways out of a page, the header's Back or "Back to Nouride Home": `rule` is
/// `link_policy`'s for it, asked with the window's own history, and what it answers is done here. Never inside the
/// navigation's own call, which is still deciding the link.
fn way_out(handle: &AppHandle, app: &Arc<App>, rule: fn(&[&str], usize, bool, &str) -> Back) {
  let (h, app, handle_for_menu) = (handle.clone(), app.clone(), handle.clone());
  std::thread::spawn(move || {
    let Some(window) = h.get_webview_window(LABEL) else { return };
    // The cat, or still opening, is the app's own page in this window: nothing of the dashboard is on screen.
    let shown = dashboard_shown(&window);
    let w = window.clone();
    let _ = window.with_webview(move |webview| {
      let (pages, current) = history::read(&webview);
      let pages: Vec<&str> = pages.iter().map(String::as_str).collect();
      match rule(&pages, current, shown, &app.dashboard().1) {
        Back::Page => history::go_back(&webview),
        Back::Ask => ask_to_leave(&h, &app, &w),
        Back::Leave => leave(&h),
      }
    });
    crate::app_menu::refresh(&handle_for_menu);
  });
}

/// "Go back to Nouride Home?", as a sheet on the dashboard's window: Go back leaves, Stay changes nothing.
fn ask_to_leave(handle: &AppHandle, app: &Arc<App>, window: &WebviewWindow) {
  if ASKING.swap(true, Ordering::SeqCst) {
    return;
  }
  let (h, app) = (handle.clone(), app.clone());
  applog::write(&app.layout.app_log(), "the dashboard's way back to Nouride Home: asked first");
  handle
    .dialog()
    .message(crate::words::t(looks::leave::BODY))
    .title(crate::words::t(looks::leave::TITLE))
    .buttons(MessageDialogButtons::OkCancelCustom(crate::words::t(looks::leave::GO_BACK), crate::words::t(looks::leave::STAY)))
    .parent(window)
    .show(move |go_back| {
      ASKING.store(false, Ordering::SeqCst);
      applog::write(&app.layout.app_log(), if go_back { "the dashboard's way back to Nouride Home: go back" } else { "the dashboard's way back to Nouride Home: stay" });
      if go_back {
        leave(&h);
      }
    });
}

/// The dashboard's window closes, which hides it for a while (`hide_kept`), and Nouride Home comes forward, made again
/// if it was closed.
fn leave(handle: &AppHandle) {
  let h = handle.clone();
  std::thread::spawn(move || {
    if let Some(w) = h.get_webview_window(LABEL) {
      let _ = w.close();
    }
    windows::main::show(&h);
  });
}

/// Where a download goes: the folder WebKit chose (the person's Downloads), under the name the page or the server gave
/// it, made safe, never over a file there.
fn keep_in_downloads(chosen: &Path) -> PathBuf {
  let dir = chosen.parent().map(PathBuf::from).unwrap_or_default();
  let suggested = chosen.file_name().and_then(|n| n.to_str()).unwrap_or_default();
  let original = downloads::before_webkit_numbering(suggested, |n| dir.join(n).exists());
  downloads::free_path(&dir, &downloads::safe(&original))
}

/// The line at the foot of the dashboard's page.
fn line(webview: &Webview, key: &str, name: &str) {
  let _ = webview.eval(downloads::line_call(&crate::words::t(key).replace("{name}", name)));
}

/// Whether the window shows this computer's own Nouride, the one the app installed: the only one it signs in to.
fn local(app: &App) -> bool {
  app.ours() && app.where_() != Some(Where::Remote)
}

/// The sign-in page of this computer's Nouride is on its way into the window: unless a round from it just ran, or the
/// last gave up and left the page to show, cancel it, sign in again, and go back where the person was. The page stays
/// hidden meanwhile (`device_sign_in::watch_script`). Never through the app's own opening page: a load of it right
/// before the dashboard's won the race on a Mac and left the window on the cat. A page load let through returns true.
fn sign_in_again(handle: &AppHandle, app: &Arc<App>, url: &Url) -> bool {
  if SHOW_SIGN_IN.swap(false, Ordering::SeqCst) {
    return true;
  }
  {
    let mut last = LAST_ROUND.lock().unwrap_or_else(|e| e.into_inner());
    let now = applog::now_ms();
    if !device_sign_in::again(*last, now) {
      applog::write(&app.layout.app_log(), "dashboard sign-in: the sign-in page again within seconds, left on screen");
      return true;
    }
    *last = Some(now);
  }
  let (h, app, url) = (handle.clone(), app.clone(), url.clone());
  std::thread::spawn(move || {
    let Some(window) = h.get_webview_window(LABEL) else { return };
    let target = if sign_in(&app, &window).is_ok() {
      device_sign_in::after_sign_in(url.as_str(), &app.build.origin())
    } else {
      SHOW_SIGN_IN.store(true, Ordering::SeqCst);
      url.to_string()
    };
    if let Ok(target) = Url::parse(&target) {
      let _ = window.navigate(target);
    }
  });
  false
}

/// One round with the app's device token (`device_sign_in::round`), the session handed to the window; when it gave up,
/// the last answer's code. Blocking: never on the main thread.
fn sign_in(app: &App, window: &WebviewWindow) -> Result<(), u16> {
  let mut nouride = device_sign_in::Local {
    origin: app.build.origin(),
    control_token: app.layout.control_token(),
    token_file: app.layout.device_token(),
    label: device_sign_in::label(&device_sign_in::computer_name()),
  };
  let pair = match device_sign_in::round(nouride.kept(), &mut nouride) {
    Outcome::SignedIn(pair) => pair,
    Outcome::GaveUp(code) => {
      applog::write(&app.layout.app_log(), &format!("dashboard sign-in: gave up after HTTP {code}"));
      return Err(code);
    }
  };
  let Some((name, value)) = pair.split_once('=') else { return Err(200) };
  let cookie = Cookie::build((name.to_owned(), value.to_owned())).domain("127.0.0.1").path("/").http_only(true).build();
  match window.set_cookie(cookie) {
    Ok(()) => {
      applog::write(&app.layout.app_log(), "dashboard sign-in: session handed to the window");
      Ok(())
    }
    Err(e) => {
      applog::write(&app.layout.app_log(), &format!("dashboard sign-in: could not set the session: {e}"));
      Err(200)
    }
  }
}
