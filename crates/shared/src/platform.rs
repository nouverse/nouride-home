//! What differs from one system to the next, asked in one place: whether Nouride itself runs on it.

/// Whether Nouride runs on a system, named as `std::env::consts::OS` names it. Nouride is built for macOS and Linux.
/// Anywhere else, Windows today, the app opens a Nouride on another computer and never installs one: its first
/// question still offers "Run it on this computer", marked as coming, and no answer makes this computer its home.
pub fn runs_nouride(os: &str) -> bool {
  matches!(os, "macos" | "linux")
}

/// On the system this binary was built for.
pub fn runs_here() -> bool {
  runs_nouride(std::env::consts::OS)
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn nouride_runs_on_the_systems_it_is_built_for() {
    assert!(runs_nouride("macos"));
    assert!(runs_nouride("linux"));
  }

  #[test]
  fn nouride_does_not_run_on_windows_yet_nor_on_a_system_nobody_named() {
    assert!(!runs_nouride("windows"));
    assert!(!runs_nouride("freebsd"));
    assert!(!runs_nouride(""));
  }

  #[test]
  fn this_binary_asks_about_its_own_system() {
    assert_eq!(runs_here(), runs_nouride(std::env::consts::OS));
  }
}
