//! Nouride Home's own update, as last heard from this repository's releases (Tauri's updater reads the newest
//! release's latest.json): what the menu bar, the dot on Versions and updates, Home's versions line and the one
//! notification say. Asked when the app opens (15 minutes apart at most) and twice a day while it runs, as Android's
//! `Updates` is. A check that could not ask keeps the last answer, as no answer is not "up to date". The notification
//! goes out once for each version; the menu bar and the dot say it for as long as it waits. A developer's build is
//! never asked (`shared::version::newer` refuses its version, and the app does not ask for it).

use std::io;

use shared::prefs::Prefs;
use shared::{version, AppStep};

pub use crate::notice::{due, ON_OPEN_MS, TWICE_A_DAY_MS};

const READY: &str = "app_update_ready";
const CHECKED_AT: &str = "app_update_checked_at";
const TOLD: &str = "app_update_told";

/// `ready` while it is newer than the app running. Pure.
pub fn waiting(ready: Option<&str>, running: &str) -> Option<String> {
  ready.filter(|ready| version::newer(ready, running)).map(str::to_owned)
}

/// Whether the notification goes out: a version waits that the person was not told of yet. Pure.
pub fn tell(waiting: Option<&str>, told: Option<&str>) -> bool {
  waiting.is_some() && waiting != told
}

/// Whether an answer may redraw the Versions card: not while an update is on its way, nor over its failure, which the
/// person is reading. Pure.
pub fn card_takes(step: AppStep) -> bool {
  matches!(step, AppStep::Checking | AppStep::UpToDate | AppStep::Ready | AppStep::CheckFailed)
}

pub struct AppUpdates {
  prefs: Prefs,
}

impl AppUpdates {
  pub fn new(prefs: Prefs) -> AppUpdates {
    AppUpdates { prefs }
  }

  /// The version waiting, held against the app running now.
  pub fn waiting(&self, running: &str) -> Option<String> {
    waiting(self.prefs.get(READY).as_deref(), running)
  }

  pub fn checked_at(&self) -> u64 {
    self.prefs.get_u64(CHECKED_AT)
  }

  /// Keeps an answer: the version found, or `None` for up to date. A check that could not ask does not call this.
  pub fn remember(&self, found: Option<&str>, now_ms: u64) -> io::Result<()> {
    let now = now_ms.to_string();
    self.prefs.set(&[(READY, found), (CHECKED_AT, Some(&now))])
  }

  /// Whether to tell the person of the version waiting now, and if so, that it is told: once for each version.
  pub fn tell_once(&self, running: &str) -> io::Result<Option<String>> {
    let waiting = self.waiting(running);
    if !tell(waiting.as_deref(), self.prefs.get(TOLD).as_deref()) {
      return Ok(None);
    }
    self.prefs.set(&[(TOLD, waiting.as_deref())])?;
    Ok(waiting)
  }

  /// The person saw it already (the Versions screen found it): no notification for this version.
  pub fn seen(&self, version: &str) -> io::Result<()> {
    self.prefs.set(&[(TOLD, Some(version))])
  }
}

#[cfg(test)]
mod tests {
  use super::*;

  fn store(name: &str) -> AppUpdates {
    let dir = std::env::temp_dir().join(format!("updates-app-{name}-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    AppUpdates::new(Prefs::new(dir.join("prefs.json")))
  }

  #[test]
  fn a_newer_release_waits_until_the_app_running_is_that_version_or_newer() {
    assert_eq!(waiting(Some("0.2.5"), "0.2.4").as_deref(), Some("0.2.5"));
    assert_eq!(waiting(Some("0.2.4"), "0.2.4"), None);
    assert_eq!(waiting(Some("0.2.4"), "0.2.5"), None);
    assert_eq!(waiting(None, "0.2.4"), None);
    assert_eq!(waiting(Some("0.2.5"), "0.0.0-dev"), None);
  }

  #[test]
  fn the_person_is_told_once_for_each_version() {
    assert!(tell(Some("0.2.5"), None));
    assert!(!tell(Some("0.2.5"), Some("0.2.5")));
    assert!(tell(Some("0.2.6"), Some("0.2.5")));
    assert!(!tell(None, Some("0.2.5")));
    let store = store("tell");
    store.remember(Some("0.2.5"), 1_000).unwrap();
    assert_eq!(store.tell_once("0.2.4").unwrap().as_deref(), Some("0.2.5"));
    assert_eq!(store.tell_once("0.2.4").unwrap(), None);
    store.remember(Some("0.2.6"), 2_000).unwrap();
    assert_eq!(store.tell_once("0.2.4").unwrap().as_deref(), Some("0.2.6"));
  }

  #[test]
  fn a_version_found_on_the_versions_screen_is_not_told_again() {
    let store = store("seen");
    store.remember(Some("0.2.5"), 1_000).unwrap();
    store.seen("0.2.5").unwrap();
    assert_eq!(store.tell_once("0.2.4").unwrap(), None);
    assert_eq!(store.waiting("0.2.4").as_deref(), Some("0.2.5"));
  }

  #[test]
  fn an_answer_is_kept_with_its_time_and_up_to_date_clears_it() {
    let store = store("remember");
    assert_eq!(store.checked_at(), 0);
    store.remember(Some("0.2.5"), 1_000).unwrap();
    assert_eq!(store.checked_at(), 1_000);
    assert_eq!(store.waiting("0.2.4").as_deref(), Some("0.2.5"));
    // After the update the same answer waits for nothing.
    assert_eq!(store.waiting("0.2.5"), None);
    store.remember(None, 2_000).unwrap();
    assert_eq!(store.waiting("0.2.4"), None);
    assert_eq!(store.checked_at(), 2_000);
  }

  #[test]
  fn an_answer_never_redraws_an_update_on_its_way_or_its_failure() {
    for step in [AppStep::Checking, AppStep::UpToDate, AppStep::Ready, AppStep::CheckFailed] {
      assert!(card_takes(step), "{step:?}");
    }
    for step in [AppStep::Downloading, AppStep::Installing, AppStep::DownloadFailed, AppStep::InstallFailed] {
      assert!(!card_takes(step), "{step:?}");
    }
  }

  #[test]
  fn asked_when_the_app_opens_and_twice_a_day_while_it_runs() {
    assert!(!due(14 * 60 * 1000, 0, ON_OPEN_MS));
    assert!(due(15 * 60 * 1000, 0, ON_OPEN_MS));
    assert!(!due(11 * 60 * 60 * 1000, 0, TWICE_A_DAY_MS));
    assert!(due(12 * 60 * 60 * 1000, 0, TWICE_A_DAY_MS));
  }
}
