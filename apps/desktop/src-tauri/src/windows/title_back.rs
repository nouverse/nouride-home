//! The Back the dashboard's window draws in its own title bar, beside the window's buttons, while the page on screen
//! is one of Nouride's that draws no way back (`link_policy::window_back`): a file opened as it is, a PDF in WebKit's
//! own viewer above all, which leaves nothing of the dashboard's in the window. It needs nothing from the page and does
//! what the View menu's Back does (`app_menu::BACK`): a page back, and at the first page "Go back to Nouride Home?".
//! Hidden over the dashboard's own pages, which draw their own ways out.

use std::sync::Mutex;

use tauri::WebviewWindow;

/// Whether AppKit was last told to show the window's Back, and nothing yet for a new window
/// (`link_policy::window_back_change`).
static TOLD: Mutex<Option<bool>> = Mutex::new(None);

/// Put in a new dashboard window's title bar, hidden until a page asks for it.
pub fn install(window: &WebviewWindow) {
  *TOLD.lock().unwrap_or_else(|e| e.into_inner()) = None;
  #[cfg(target_os = "macos")]
  {
    let (w, words) = (window.clone(), crate::words::t(looks::window::BACK_WORDS));
    let _ = window.run_on_main_thread(move || {
      mac::on_window(&w, |ns, mtm| {
        mac::install(ns, mtm, &words);
        // As the page that loaded meanwhile asked, or hidden.
        mac::show(ns, *TOLD.lock().unwrap_or_else(|e| e.into_inner()) == Some(true));
      })
    });
  }
  #[cfg(not(target_os = "macos"))]
  let _ = window;
}

/// Shown or hidden by the page on screen, at the Nouride the window shows (`origin`). Off the main thread: reading the
/// window's address asks the main thread.
pub fn follow(window: &WebviewWindow, origin: &str) {
  let wanted = window.url().is_ok_and(|url| link_policy::window_back(url.as_str(), origin));
  {
    let mut told = TOLD.lock().unwrap_or_else(|e| e.into_inner());
    if link_policy::window_back_change(*told, wanted).is_none() {
      return;
    }
    *told = Some(wanted);
  }
  #[cfg(target_os = "macos")]
  {
    let w = window.clone();
    let _ = window.run_on_main_thread(move || mac::on_window(&w, |ns, _| mac::show(ns, wanted)));
  }
}

#[cfg(target_os = "macos")]
mod mac {
  use std::ptr::null_mut;
  use std::sync::atomic::{AtomicPtr, Ordering};
  use std::sync::Once;

  use objc2::rc::Retained;
  use objc2::runtime::{AnyObject, NSObject};
  use objc2::{define_class, msg_send, sel, AnyThread, MainThreadMarker, MainThreadOnly};
  use objc2_app_kit::{
    NSAutoresizingMaskOptions, NSBezelStyle, NSButton, NSCellImagePosition, NSImage, NSLayoutAttribute,
    NSTitlebarAccessoryViewController, NSView, NSWindow,
  };
  use objc2_foundation::{NSObjectProtocol, NSPoint, NSRect, NSSize, NSString};
  use tauri::{AppHandle, Manager, WebviewWindow};

  /// A standard title bar's height: AppKit sets the accessory's own, and the button stays centred in it.
  const BAR: f64 = 28.0;
  /// The room left of the button, after the window's own buttons.
  const GAP: f64 = 6.0;

  define_class!(
    // SAFETY: NSObject has no subclassing requirements, and the class implements no Drop.
    #[unsafe(super(NSObject))]
    #[name = "NourideHomeWindowBack"]
    struct Pressed;

    unsafe impl NSObjectProtocol for Pressed {}

    impl Pressed {
      #[unsafe(method(back:))]
      fn back(&self, _sender: Option<&AnyObject>) {
        if let Some(handle) = HANDLE.get() {
          crate::app_menu::press(handle, crate::app_menu::BACK);
        }
      }
    }
  );

  static HANDLE: std::sync::OnceLock<AppHandle> = std::sync::OnceLock::new();
  static MADE: Once = Once::new();
  /// The button's target, made once and kept for the app's life: a control holds its target weakly.
  static TARGET: AtomicPtr<Pressed> = AtomicPtr::new(null_mut());

  fn target() -> &'static AnyObject {
    MADE.call_once(|| {
      let this = Pressed::alloc().set_ivars(());
      // SAFETY: NSObject's init, on a freshly allocated object of a subclass with no ivars to set up.
      let made: Retained<Pressed> = unsafe { msg_send![super(this), init] };
      TARGET.store(Retained::into_raw(made), Ordering::SeqCst);
    });
    // SAFETY: set once above and never released.
    unsafe { &*TARGET.load(Ordering::SeqCst).cast::<AnyObject>() }
  }

  /// `then` with the window's NSWindow, on the main thread, where it is called.
  pub fn on_window(window: &WebviewWindow, then: impl FnOnce(&NSWindow, MainThreadMarker)) {
    let _ = HANDLE.set(window.app_handle().clone());
    let (Some(mtm), Ok(ns)) = (MainThreadMarker::new(), window.ns_window()) else { return };
    // SAFETY: the window's own NSWindow, alive while the window is, and used on the main thread only.
    then(unsafe { &*ns.cast::<NSWindow>() }, mtm);
  }

  /// A push button with the system's back chevron and the word, in a view as tall as the title bar, after the
  /// window's buttons. The window's only title-bar accessory, which stays in the title bar, empty, while the button is
  /// hidden (`show`).
  pub fn install(window: &NSWindow, mtm: MainThreadMarker, words: &str) {
    if window.titlebarAccessoryViewControllers().count() > 0 {
      return;
    }
    let title = NSString::from_str(words);
    let chevron = NSImage::imageWithSystemSymbolName_accessibilityDescription(&NSString::from_str("chevron.backward"), None);
    // SAFETY: the target answers `back:`, and is kept for the app's life.
    let button = unsafe {
      match &chevron {
        Some(image) => NSButton::buttonWithTitle_image_target_action(&title, image, Some(target()), Some(sel!(back:)), mtm),
        None => NSButton::buttonWithTitle_target_action(&title, Some(target()), Some(sel!(back:)), mtm),
      }
    };
    button.setBezelStyle(NSBezelStyle::Push);
    button.setImagePosition(NSCellImagePosition::ImageLeading);
    button.sizeToFit();
    let size = button.frame().size;
    button.setFrameOrigin(NSPoint::new(GAP, ((BAR - size.height) / 2.0).floor()));
    button.setAutoresizingMask(NSAutoresizingMaskOptions::ViewMinYMargin | NSAutoresizingMaskOptions::ViewMaxYMargin);
    let view = NSView::initWithFrame(NSView::alloc(mtm), NSRect::new(NSPoint::new(0.0, 0.0), NSSize::new(size.width + GAP, BAR)));
    button.setHidden(true);
    view.addSubview(&button);
    let accessory = NSTitlebarAccessoryViewController::new(mtm);
    accessory.setView(&view);
    accessory.setLayoutAttribute(NSLayoutAttribute::Leading);
    window.addTitlebarAccessoryViewController(&accessory);
  }

  /// The button itself is shown or hidden, never its accessory: on a real Mac the title bar put an accessory told to
  /// hide back on screen, over the dashboard's sign-in page.
  pub fn show(window: &NSWindow, shown: bool) {
    for accessory in window.titlebarAccessoryViewControllers().to_vec() {
      for button in accessory.view().subviews().to_vec() {
        button.setHidden(!shown);
      }
    }
  }
}
