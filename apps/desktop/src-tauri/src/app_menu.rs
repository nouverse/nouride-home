//! The menus along the top of the screen while the app is in front: Tauri's own (the app's, File, Edit with copy and
//! paste, View, Window, Help), with two ways to Nouride Home's window that need nothing from the dashboard's page, so
//! a page that breaks never leaves the person without one: Settings… (⌘,) in the app's menu, and the app's name in the
//! Window menu. The app's menu ends with the menu bar's Quit Nouride (⌘Q) in place of the system's own Quit, which
//! would end the app without a word and leave nothing to say Nouride runs. The View menu starts with Back (⌘[) and
//! Forward (⌘]), the dashboard's window's: each is offered only while it can do something (`link_policy::ways`).

use std::sync::{Arc, Mutex};

use link_policy::Ways;
use tauri::menu::{Menu, MenuItem, MenuItemKind, PredefinedMenuItem, WINDOW_SUBMENU_ID};
use tauri::{AppHandle, Manager, Wry};

use crate::state::App;
use crate::words::t;
use crate::{commands, windows};

pub const SETTINGS: &str = looks::window::MENU_SETTINGS;
pub const HOME: &str = "menu_home";
/// Its own id: every menu event comes here, the menu bar's `quit` too, which the menu bar answers itself.
pub const QUIT: &str = "menu_quit";
pub const BACK: &str = "menu_back";
pub const FORWARD: &str = "menu_forward";

/// The View menu's Back and Forward, kept to grey them and offer them again, with what they were last told.
pub struct WayItems {
  back: MenuItem<Wry>,
  forward: MenuItem<Wry>,
  last: Mutex<Ways>,
}

pub fn build(handle: &AppHandle, app_name: &str) -> tauri::Result<Menu<Wry>> {
  let menu = Menu::default(handle)?;
  // The app's menu comes first on a Mac: Settings… goes under About and its line, as every Mac app has it.
  #[cfg(target_os = "macos")]
  if let Some(MenuItemKind::Submenu(app_menu)) = menu.items()?.first() {
    let settings = MenuItem::with_id(handle, SETTINGS, t(SETTINGS), true, Some("CmdOrCtrl+,"))?;
    app_menu.insert_items(&[&settings, &PredefinedMenuItem::separator(handle)?], 2)?;
    let items = app_menu.items()?;
    let system_quit = items.iter().position(|i| matches!(i, MenuItemKind::Predefined(p) if p.text().is_ok_and(|w| w.starts_with("Quit"))));
    if let Some(at) = system_quit {
      app_menu.remove_at(at)?;
      app_menu.insert(&MenuItem::with_id(handle, QUIT, t(looks::tray::QUIT_WORDS), true, Some("CmdOrCtrl+Q"))?, at)?;
    }
  }
  // Back and Forward lead the View menu, where Safari has them under History: greyed until the dashboard's window is
  // in front (`refresh`). Tauri gives a Mac's menus a View menu, found by the word it carries.
  #[cfg(target_os = "macos")]
  for item in menu.items()? {
    let MenuItemKind::Submenu(view) = item else { continue };
    if view.text().is_ok_and(|words| words == "View") {
      let back = MenuItem::with_id(handle, BACK, t(BACK), false, Some("CmdOrCtrl+["))?;
      let forward = MenuItem::with_id(handle, FORWARD, t(FORWARD), false, Some("CmdOrCtrl+]"))?;
      view.insert_items(&[&back, &forward, &PredefinedMenuItem::separator(handle)?], 0)?;
      handle.manage(WayItems { back, forward, last: Mutex::new(Ways::default()) });
    }
  }
  if let Some(MenuItemKind::Submenu(window)) = menu.get(WINDOW_SUBMENU_ID) {
    let home = MenuItem::with_id(handle, HOME, app_name, true, None::<&str>)?;
    window.append_items(&[&PredefinedMenuItem::separator(handle)?, &home])?;
  }
  Ok(menu)
}

/// Called for every menu event, the menu bar icon's too: only these are this menu's. A mouse's side buttons press
/// Back and Forward too (`mouse`).
pub fn press(handle: &AppHandle, id: &str) {
  let app = || handle.state::<Arc<App>>().inner().clone();
  match id {
    SETTINGS => windows::main::show_at(handle, "settings"),
    HOME => windows::main::show(handle),
    QUIT => commands::quit_now(handle, &app()),
    BACK => windows::dashboard::back(handle, &app()),
    FORWARD => windows::dashboard::forward(handle, &app()),
    _ => {}
  }
}

/// Greys or offers Back and Forward by what they can do now: asked as the dashboard's window comes forward or goes,
/// after either is pressed, and every second while that window lives (`windows::dashboard::follow_ways`). A menu item
/// is touched only when its answer changed.
pub fn refresh(handle: &AppHandle) {
  let (Some(_), Some(app)) = (handle.try_state::<WayItems>(), handle.try_state::<Arc<App>>()) else { return };
  let h = handle.clone();
  windows::dashboard::ways(handle, app.inner(), move |ways| {
    let Some(items) = h.try_state::<WayItems>() else { return };
    let mut last = items.last.lock().unwrap_or_else(|e| e.into_inner());
    if *last == ways {
      return;
    }
    *last = ways;
    let _ = items.back.set_enabled(ways.back);
    let _ = items.forward.set_enabled(ways.forward);
  });
}

/// What Back and Forward were last told, for the Dev build's hooks.
#[cfg(feature = "dev")]
pub fn offered(handle: &AppHandle) -> Ways {
  handle.try_state::<WayItems>().map(|items| *items.last.lock().unwrap_or_else(|e| e.into_inner())).unwrap_or_default()
}
