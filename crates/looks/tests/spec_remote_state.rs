//! spec/fixtures/remote-state.json, which the Android app's tests read too: what Home's card says about Nouride on
//! another computer, from its last answer and whether the person asked again.

use looks::status::{self, ASKED_AGAIN_SHOWN_MS};
use serde_json::Value;
use shared::Reply;

fn fixture() -> Value {
  let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../spec/fixtures/remote-state.json");
  serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
}

fn reply(v: &Value) -> Option<Reply> {
  match v.as_str() {
    None => None,
    Some("answers") => Some(Reply::Answers),
    Some("down") => Some(Reply::Down),
    Some("unsure") => Some(Reply::Unsure),
    Some(other) => panic!("no such reply: {other}"),
  }
}

#[test]
fn every_state_looks_as_the_spec_says() {
  let spec = fixture();
  let cases = spec["states"].as_array().unwrap();
  assert!(cases.len() >= 8);
  for case in cases {
    let expected = case.get("desktop").unwrap_or(&case["expect"]);
    let look = status::remote(reply(&case["reply"]), case["asked_again"].as_bool().unwrap());
    assert_eq!(&serde_json::to_value(look).unwrap(), expected, "{case}");
  }
}

#[test]
fn reconnecting_stays_up_as_long_as_the_spec_says() {
  assert_eq!(fixture()["asked_again_shown_ms"].as_u64(), Some(ASKED_AGAIN_SHOWN_MS));
}
