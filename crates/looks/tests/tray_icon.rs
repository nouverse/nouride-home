//! The menu bar draws the cat in its helmet, the brim line and the N cut out (`tray-helmet.png`), in both builds; the
//! plain silhouette (`tray.png`) is kept beside it. Both are 44-pixel template images made by `scripts/make-icons.py`.

const TRAY_RS: &str = include_str!("../../../apps/desktop/src-tauri/src/tray.rs");
const HELMET: &[u8] = include_bytes!("../../../apps/desktop/src-tauri/icons/tray-helmet.png");
const HELMET_DEV: &[u8] = include_bytes!("../../../apps/desktop/src-tauri/icons-dev/tray-helmet.png");
const PLAIN: &[u8] = include_bytes!("../../../apps/desktop/src-tauri/icons/tray.png");
const PLAIN_DEV: &[u8] = include_bytes!("../../../apps/desktop/src-tauri/icons-dev/tray.png");

/// Width, height and colour type from a PNG's IHDR chunk.
fn header(png: &[u8]) -> (u32, u32, u8) {
  assert_eq!(&png[..8], b"\x89PNG\r\n\x1a\n", "not a PNG");
  assert_eq!(&png[12..16], b"IHDR", "IHDR is not the first chunk");
  let width = u32::from_be_bytes(png[16..20].try_into().unwrap());
  let height = u32::from_be_bytes(png[20..24].try_into().unwrap());
  (width, height, png[25])
}

#[test]
fn both_builds_draw_the_helmet() {
  assert!(TRAY_RS.contains(r#"include_bytes!("../icons/tray-helmet.png")"#), "the release build draws another icon");
  assert!(TRAY_RS.contains(r#"include_bytes!("../icons-dev/tray-helmet.png")"#), "the Dev build draws another icon");
  assert!(!TRAY_RS.contains("tray.png"), "the plain silhouette is kept, not drawn");
}

#[test]
fn the_icons_are_44_pixel_rgba_templates() {
  for png in [HELMET, HELMET_DEV, PLAIN, PLAIN_DEV] {
    assert_eq!(header(png), (44, 44, 6));
  }
}

#[test]
fn the_helmet_is_not_the_plain_silhouette() {
  assert_ne!(HELMET, PLAIN);
  assert_ne!(HELMET_DEV, PLAIN_DEV);
  assert_ne!(HELMET, HELMET_DEV);
}
