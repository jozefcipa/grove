import AppKit

/// Light / dark / follow-the-system, chosen in Settings.
enum AppearanceMode: String, CaseIterable {
  case system, light, dark

  private static let key = "appearance"

  var title: String { rawValue.capitalized }

  static var current: AppearanceMode {
    UserDefaults.standard.string(forKey: key).flatMap(AppearanceMode.init) ?? .system
  }

  @MainActor
  static func set(_ mode: AppearanceMode) {
    UserDefaults.standard.set(mode.rawValue, forKey: key)
    apply()
  }

  @MainActor
  static func apply() {
    switch current {
    case .system: NSApp.appearance = nil
    case .light: NSApp.appearance = NSAppearance(named: .aqua)
    case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
    }
  }
}
