import NourideHomeRules
import SwiftUI
import UIKit

/// Nouride's soft colours, the dashboard's and the other apps': a cream page and white cards, peach for the one main
/// button, lavender for where the person is, sage mint for what moves or is done, pink for what needs the person.
/// Each has its night form, a violet grey that is never black. Words in a colour take its deepened shade.
enum Palette {
  static let background = pair(0xFAF7F2, 0x1B1A24)
  static let surface = pair(0xFFFFFF, 0x272534)
  static let line = pair(0xEDEDEE, 0x3B3947)
  static let ink = pair(0x221E2E, 0xEFEDF5)
  static let muted = pair(0x696671, 0xA9A7B1)
  static let brand = pair(0xF08A6C, 0xF29A7E)
  static let onBrand = pair(0x221E2E, 0x22202C)
  static let brandText = pair(0x993B1F, 0xF29A7E)
  static let brandSoft = pair(0xFDF1ED, 0x3F333D)
  static let place = pair(0x5E48B0, 0xB0A2F8)
  static let placeSoft = pair(0xEDEAFB, 0x3C3852)
  static let progress = pair(0x7FCDB4, 0x86D5BD)
  static let goodSoft = pair(0xE5F5F0, 0x343E47)
  static let warn = pair(0x9A3355, 0xF08FAB)
  static let warnSoft = pair(0xFDEDF1, 0x3F3242)
  static let heroLight = pair(0xEFECFC, 0x39354E)
  /// Light at night as well: the cat's helmet is black and would vanish on a dark disc.
  static let iconBackground = pair(0xEFEAFB, 0xD4CCF0)

  static func ui(_ day: UInt32, _ night: UInt32) -> UIColor {
    UIColor { $0.userInterfaceStyle == .dark ? solid(night) : solid(day) }
  }

  private static func pair(_ day: UInt32, _ night: UInt32) -> Color { Color(ui(day, night)) }

  private static func solid(_ rgb: UInt32) -> UIColor {
    UIColor(red: CGFloat((rgb >> 16) & 0xff) / 255, green: CGFloat((rgb >> 8) & 0xff) / 255, blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
  }

  /// The colour at the left of Home's card, which says how Nouride is before its words do.
  static func mood(_ tone: Tone) -> Color {
    switch tone {
    case .calm: return heroLight
    case .busy: return surface
    case .good: return goodSoft
    case .warn: return warnSoft
    }
  }
}

/// The dashboard's type: Fredoka for headings, Manrope for everything else, DM Mono for an address. The names are the
/// files' own (`UIAppFonts` in Info.plist lists them).
enum Typeface {
  static func heading(_ size: CGFloat) -> Font { .custom("FredokaLight-Medium", size: size) }

  static func text(_ size: CGFloat, bold: Bool = false) -> Font {
    .custom(bold ? "ManropeExtraLight-SemiBold" : "ManropeExtraLight-Regular", size: size)
  }

  static func mono(_ size: CGFloat) -> Font { .custom("DMMono-Regular", size: size) }
}

/// The one main button of a screen: a peach pill, ink words on it, never white.
struct MainButton: ButtonStyle {
  @Environment(\.isEnabled) private var enabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(Typeface.text(17, bold: true))
      .foregroundColor(Palette.onBrand)
      .frame(maxWidth: .infinity, minHeight: 56)
      .background(Capsule().fill(Palette.brand))
      .opacity(configuration.isPressed || !enabled ? 0.6 : 1)
  }
}

/// What is rarely pressed: words in the peach's deepened shade, with a finger's room around them.
struct QuietButton: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(Typeface.text(16, bold: true))
      .foregroundColor(Palette.brandText)
      .frame(maxWidth: .infinity, minHeight: 48)
      .opacity(configuration.isPressed ? 0.6 : 1)
  }
}

extension View {
  /// A card: round corners, a hairline, a soft shadow.
  func card<Fill: ShapeStyle>(_ fill: Fill) -> some View {
    let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
    return padding(20)
      .frame(maxWidth: .infinity)
      .background(shape.fill(fill))
      .overlay(shape.stroke(Palette.line, lineWidth: 1))
      .shadow(color: Color.black.opacity(0.06), radius: 14, y: 6)
  }

  /// A screen of the app's own: its content at a readable width on the cream page, scrolling when the keyboard or a
  /// large type size leaves it no room.
  func page() -> some View {
    ScrollView {
      self.padding(20).frame(maxWidth: 560)
    }
    .frame(maxWidth: .infinity)
    .background(Palette.background.ignoresSafeArea())
  }
}

/// The cat's head on its lavender disc, at the top of a screen.
struct CatDisc: View {
  let size: CGFloat

  var body: some View {
    Image("icon_cat")
      .resizable()
      .scaledToFit()
      .padding(size * 0.12)
      .frame(width: size, height: size)
      .background(Circle().fill(Palette.iconBackground))
      .accessibilityHidden(true)
  }
}

/// The cat, in the pose that says how Nouride is.
struct Cat: View {
  let pose: Mascot
  let height: CGFloat

  var body: some View {
    Image("mascot_\(pose.rawValue)")
      .resizable()
      .scaledToFit()
      .frame(height: height)
      .accessibilityHidden(true)
  }
}
