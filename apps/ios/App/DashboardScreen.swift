import NourideHomeRules
import SwiftUI
import UIKit
import WebKit

/// The dashboard's screen, over Home: the web view, the cat while it opens or when Nouride does not answer, the one
/// question before leaving, and a downloaded file's share sheet.
struct DashboardScreen: View {
  @StateObject private var dashboard: Dashboard
  private let leave: () -> Void

  init(base: String, leave: @escaping () -> Void) {
    _dashboard = StateObject(wrappedValue: Dashboard(base: base))
    self.leave = leave
  }

  var body: some View {
    ZStack {
      Palette.background.ignoresSafeArea()
      WebPage(web: dashboard.web)
        .safeAreaInset(edge: .top, spacing: 0) {
          if dashboard.file && dashboard.shown && dashboard.failed == nil { fileBar }
        }
      if dashboard.failed != nil {
        notAnswering
      } else if !dashboard.shown {
        opening
      }
      if let line = dashboard.line {
        VStack {
          Spacer()
          Text(line)
            .font(Typeface.text(14, bold: true))
            .foregroundColor(Palette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Capsule().fill(Palette.surface))
            .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.08), radius: 10, y: 4)
            .padding(16)
        }
      }
    }
    .onAppear {
      dashboard.leave = leave
      dashboard.open()
    }
    // The one question this screen asks over itself: leaving loses the page a person is on.
    .alert(Words.leaveDashboardTitle, isPresented: $dashboard.asking) {
      Button(Words.leaveDashboard, action: leave)
      Button(Words.stay, role: .cancel) {}
    } message: {
      Text(Words.leaveDashboardBody)
    }
    .sheet(item: $dashboard.share, onDismiss: nil) { one in
      ShareSheet(file: one.file).onDisappear { dashboard.handedOn(one) }
    }
  }

  /// Over a file WebKit draws, which has none of the dashboard's ways out: Back, to the page it was opened from.
  private var fileBar: some View {
    HStack {
      Button(action: dashboard.back) {
        HStack(spacing: 6) {
          Image(systemName: "chevron.left")
          Text(Words.back)
        }
        .font(Typeface.text(16, bold: true))
        .foregroundColor(Palette.brandText)
        .frame(minHeight: 48)
      }
      .accessibilityIdentifier("file-back")
      Spacer()
    }
    .padding(.horizontal, 16)
    .background(Palette.background)
    .overlay(Rectangle().fill(Palette.line).frame(height: 1), alignment: .bottom)
  }

  /// A blank web view looked broken: the page's own colour and the cat until the dashboard is on screen. An iPhone has
  /// no Back of its own, so the way back to Home is here too.
  private var opening: some View {
    VStack(spacing: 16) {
      Cat(pose: .ride, height: 160)
      Text(Words.dashboardOpening).font(Typeface.text(17, bold: true)).foregroundColor(Palette.ink)
      ProgressView().tint(Palette.progress)
      Button(Words.backToHome, action: leave).buttonStyle(QuietButton())
    }
    .padding(32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Palette.background.ignoresSafeArea())
  }

  /// In place of WebKit's own error page.
  private var notAnswering: some View {
    VStack(spacing: 8) {
      Cat(pose: .unplugged, height: 160)
      Text(Words.dashboardUnreachableTitle)
        .font(Typeface.heading(20))
        .foregroundColor(Palette.ink)
        .multilineTextAlignment(.center)
        .padding(.top, 8)
      Text(Words.dashboardUnreachableBody)
        .font(Typeface.text(15))
        .foregroundColor(Palette.muted)
        .multilineTextAlignment(.center)
      Button(Words.actionRetry, action: dashboard.retry).buttonStyle(MainButton()).padding(.top, 12)
      Button(Words.backToHome, action: leave).buttonStyle(QuietButton())
    }
    .padding(32)
    .frame(maxWidth: 560)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Palette.background.ignoresSafeArea())
  }
}

/// The dashboard's web view, made and kept by `Dashboard`.
private struct WebPage: UIViewRepresentable {
  let web: WKWebView

  func makeUIView(context: Context) -> WKWebView { web }

  func updateUIView(_ view: WKWebView, context: Context) {}
}

/// The system's share sheet for one file: Save to Files, AirDrop, another app.
private struct ShareSheet: UIViewControllerRepresentable {
  let file: URL

  func makeUIViewController(context: Context) -> UIActivityViewController {
    UIActivityViewController(activityItems: [file], applicationActivities: nil)
  }

  func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
