//! The one notification the app posts: a new version of Nouride Home is ready (`updates::app::tell`, once for each
//! version; words in `looks::notices`). A click on it opens Versions and updates, where Update is one press. macOS
//! asks the person once whether the app may post notifications; with a no, the menu bar and the dot on Versions and
//! updates still say it. It shows in front of the app's own windows too, where the person usually is. Each version's
//! has a name of its own (`looks::notices::app_update_notification_id`) and the older ones are cleared as it is
//! posted, so the newest is shown and is the only one left.
//!
//! Asked for only when there is something to say, so a person is never asked at the app's first start, and a
//! developer's build, which is never offered an update, never asks.

use tauri::AppHandle;

use crate::state::App;
use crate::words::t;

pub fn app_update(handle: &AppHandle, app: &App, version: &str) {
  let (title, body) = looks::notices::APP_UPDATE_NOTIFICATION;
  let body = t(body).replace("{version}", version);
  #[cfg(target_os = "macos")]
  mac::post(handle, app.layout.app_log(), looks::notices::app_update_notification_id(version), t(title), body);
  #[cfg(not(target_os = "macos"))]
  let _ = (handle, app, title, body);
}

#[cfg(target_os = "macos")]
mod mac {
  use std::path::PathBuf;
  use std::sync::{Once, OnceLock};

  use block2::{DynBlock, RcBlock};
  use objc2::rc::Retained;
  use objc2::runtime::{Bool, NSObject, ProtocolObject};
  use objc2::{define_class, msg_send, AnyThread};
  use objc2_foundation::{NSError, NSObjectProtocol, NSString};
  use objc2_user_notifications::{
    UNAuthorizationOptions, UNMutableNotificationContent, UNNotification, UNNotificationPresentationOptions,
    UNNotificationRequest, UNNotificationResponse, UNUserNotificationCenter, UNUserNotificationCenterDelegate,
  };
  use tauri::AppHandle;

  use crate::applog;

  static HANDLE: OnceLock<AppHandle> = OnceLock::new();
  static DELEGATE: Once = Once::new();

  define_class!(
    // SAFETY: NSObject has no subclassing requirements, and the class implements no Drop.
    #[unsafe(super(NSObject))]
    #[name = "NourideHomeNotifications"]
    struct Delegate;

    unsafe impl NSObjectProtocol for Delegate {}

    unsafe impl UNUserNotificationCenterDelegate for Delegate {
      // Shown while the app is in front too: macOS otherwise keeps a notification of the app in front to itself.
      #[unsafe(method(userNotificationCenter:willPresentNotification:withCompletionHandler:))]
      fn will_present(
        &self,
        _center: &UNUserNotificationCenter,
        _notification: &UNNotification,
        done: &DynBlock<dyn Fn(UNNotificationPresentationOptions)>,
      ) {
        done.call((UNNotificationPresentationOptions::Banner | UNNotificationPresentationOptions::List,));
      }

      #[unsafe(method(userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:))]
      fn did_receive(&self, _center: &UNUserNotificationCenter, _response: &UNNotificationResponse, done: &DynBlock<dyn Fn()>) {
        if let Some(handle) = HANDLE.get() {
          crate::windows::main::show_at(handle, "versions");
        }
        done.call(());
      }
    }
  );

  /// The center's delegate, made once and kept for the app's life (the center holds it weakly).
  fn delegate(center: &UNUserNotificationCenter) {
    DELEGATE.call_once(|| {
      let this = Delegate::alloc().set_ivars(());
      // SAFETY: NSObject's init, on a freshly allocated object of a subclass with no ivars to set up.
      let delegate: Retained<Delegate> = unsafe { msg_send![super(this), init] };
      center.setDelegate(Some(ProtocolObject::from_ref(&*delegate)));
      std::mem::forget(delegate);
    });
  }

  pub fn post(handle: &AppHandle, log: PathBuf, id: String, title: String, body: String) {
    let _ = HANDLE.set(handle.clone());
    let center = UNUserNotificationCenter::currentNotificationCenter();
    delegate(&center);
    let asked = RcBlock::new(move |granted: Bool, _error: *mut NSError| {
      if !granted.as_bool() {
        applog::write(&log, "notification not shown: macOS does not let the app post notifications");
        return;
      }
      let content = UNMutableNotificationContent::new();
      content.setTitle(&NSString::from_str(&title));
      content.setBody(&NSString::from_str(&body));
      let request = UNNotificationRequest::requestWithIdentifier_content_trigger(&NSString::from_str(&id), &content, None);
      let log = log.clone();
      let added = RcBlock::new(move |error: *mut NSError| {
        // SAFETY: the center hands a valid NSError or null.
        if let Some(error) = unsafe { error.as_ref() } {
          applog::write(&log, &format!("notification not shown: {}", error.localizedDescription()));
        }
      });
      let center = UNUserNotificationCenter::currentNotificationCenter();
      // The app posts nothing else: what is left in Notification Center is an older version's.
      center.removeAllDeliveredNotifications();
      center.addNotificationRequest_withCompletionHandler(&request, Some(&added));
    });
    center.requestAuthorizationWithOptions_completionHandler(UNAuthorizationOptions::Alert, &asked);
  }
}
