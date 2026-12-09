//! A mouse's two side buttons page back and forward in the dashboard's window, as they do in a browser
//! (`link_policy::side_button`). WebKit gives a page those presses as the wheel's click or not at all, so the app hears
//! them from AppKit before the window does. A mouse whose own software turns its side buttons into ⌘[ and ⌘] reaches
//! the View menu's items instead, which do the same.

use tauri::AppHandle;

/// From the app's start, for the app's life. On the main thread, where AppKit hands events over.
#[cfg(target_os = "macos")]
pub fn watch(handle: &AppHandle) {
  use std::ffi::c_void;
  use std::ptr::NonNull;

  use block2::RcBlock;
  use link_policy::Way;
  use objc2::rc::Retained;
  use objc2::MainThreadMarker;
  use objc2_app_kit::{NSEvent, NSEventMask};
  use tauri::Manager;

  use crate::{app_menu, windows};

  let h = handle.clone();
  let heard = RcBlock::new(move |event: NonNull<NSEvent>| -> *mut NSEvent {
    // SAFETY: AppKit hands the monitor a live event for the length of this call.
    let pressed = unsafe { event.as_ref() };
    let Some(way) = link_policy::side_button(pressed.buttonNumber() as i64) else { return event.as_ptr() };
    let Some(mtm) = MainThreadMarker::new() else { return event.as_ptr() };
    // Only over the dashboard's window: anywhere else the press is the system's.
    let over = pressed.window(mtm).map(|window| Retained::as_ptr(&window) as *mut c_void);
    let dashboard = h.get_webview_window(windows::dashboard::LABEL).and_then(|window| window.ns_window().ok());
    if over.is_none() || over != dashboard {
      return event.as_ptr();
    }
    app_menu::press(&h, match way {
      Way::Back => app_menu::BACK,
      Way::Forward => app_menu::FORWARD,
    });
    // Taken: the page under the pointer does not get it as a click too.
    std::ptr::null_mut()
  });
  // SAFETY: the block returns the event it was given or null, and AppKit keeps the block for as long as the monitor
  // lives, which is the app's life: the monitor is never removed.
  let monitor = unsafe { NSEvent::addLocalMonitorForEventsMatchingMask_handler(NSEventMask::OtherMouseDown, &heard) };
  std::mem::forget(monitor);
}

/// No other system's side buttons are heard yet.
#[cfg(not(target_os = "macos"))]
pub fn watch(_handle: &AppHandle) {}
