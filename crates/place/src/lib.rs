//! Where Nouride runs: the person's answer, the other computer's address, and what that computer said. Android's
//! `Place`, `RemoteHost` and `RemoteReply`, with their tests.

pub mod remote_host;
pub mod remote_reply;
pub mod store;

pub use remote_host::Read;
pub use store::Store;

use shared::Where;

/// The answer from what was stored and whether the app has installed Nouride on this computer already. A computer
/// with the app's Nouride on it was answered before (an install from before the question, or a reinstall of the app
/// over its own folder), so it lands on that install rather than on the question. On a system Nouride does not run
/// on (`runs_here`, `shared::platform`), "this computer" is no answer, whatever was stored or is on disk: the person
/// is asked, and only another computer can be the answer. Pure.
pub fn answer(stored: Option<&str>, installed_here: bool, runs_here: bool) -> Option<Where> {
  let known = match stored {
    Some("HERE") if runs_here => Some(Where::Here),
    Some("REMOTE") => Some(Where::Remote),
    _ => None,
  };
  known.or(if installed_here && runs_here { Some(Where::Here) } else { None })
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn a_computer_with_the_apps_nouride_on_it_already_is_never_asked_where_it_lives() {
    assert_eq!(answer(None, true, true), Some(Where::Here));
  }

  #[test]
  fn a_new_computer_is_asked() {
    assert_eq!(answer(None, false, true), None);
  }

  #[test]
  fn an_answer_given_wins_over_what_is_on_disk() {
    assert_eq!(answer(Some("REMOTE"), true, true), Some(Where::Remote));
    assert_eq!(answer(Some("HERE"), false, true), Some(Where::Here));
  }

  #[test]
  fn an_answer_this_version_does_not_know_is_no_answer() {
    assert_eq!(answer(Some("MOON"), false, true), None);
    assert_eq!(answer(Some("MOON"), true, true), Some(Where::Here));
  }

  #[test]
  fn where_nouride_does_not_run_this_computer_is_never_the_answer() {
    assert_eq!(answer(None, false, false), None);
    // Not from a stored answer (preferences carried over from another system), and not from what is on disk.
    assert_eq!(answer(Some("HERE"), false, false), None);
    assert_eq!(answer(Some("HERE"), true, false), None);
    assert_eq!(answer(None, true, false), None);
    assert_eq!(answer(Some("REMOTE"), false, false), Some(Where::Remote));
    assert_eq!(answer(Some("REMOTE"), true, false), Some(Where::Remote));
  }
}
