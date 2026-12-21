import AppKit

/// Everything that changes between colour schemes. Each colour is itself light/dark adaptive.
struct Palette {
  let name: String
  /// Icons, links and buttons.
  let accent: NSColor
  /// Selected rows (white text sits on it).
  let selection: NSColor
  /// Small solid accents: the "New changes" pill and the change-count badges.
  let highlight: NSColor
  let onHighlight: NSColor
  /// Hunk header band in diffs.
  let hunk: NSColor

  /// Stable key for persistence ("Lagoon — blue, …" → "lagoon").
  var id: String { name.components(separatedBy: " — ")[0].lowercased() }
}

enum Theme {
  static let mono = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
  static let monoAdvance = ("M" as NSString).size(withAttributes: [.font: mono]).width
  static let lineHeight: CGFloat = 18
  static let hunkHeight: CGFloat = 30

  // MARK: palettes

  static let palettes: [Palette] = [
    Palette(
      name: "Lagoon — blue, light yellow", accent: dyn(0x2563EB, 0x7AB0FF), selection: dyn(0x2F6FE0, 0x2B5BC8),
      highlight: dyn(0xF4D35E, 0xF7DC6F), onHighlight: dyn(0x3B3000, 0x3B3000), hunk: dyn(0xE8EEF9, 0x1A2438)),
    Palette(
      name: "Grove — forest green, sand", accent: dyn(0x1B8A5A, 0x4CD9A0), selection: dyn(0x1F8A5B, 0x1F7A57),
      highlight: dyn(0xE9C46A, 0xF0D080), onHighlight: dyn(0x3A2C00, 0x3A2C00), hunk: dyn(0xE8F0EC, 0x1B2A25)),
    Palette(
      name: "Meadow — lighter green, lime", accent: dyn(0x3FA35F, 0x8BE3A4), selection: dyn(0x3E9E5E, 0x2F8A4C),
      highlight: dyn(0xB7E36A, 0xC5EC7F), onHighlight: dyn(0x1F3300, 0x1F3300), hunk: dyn(0xEAF6EC, 0x1D2B22)),
    Palette(
      name: "Sunset — coral, amber", accent: dyn(0xE4572E, 0xFF8A65), selection: dyn(0xD9481F, 0xC2461F),
      highlight: dyn(0xF4B942, 0xF6C760), onHighlight: dyn(0x3A2400, 0x3A2400), hunk: dyn(0xFBEDE6, 0x33241F)),
    Palette(
      name: "Violet — indigo, teal", accent: dyn(0x7C4DFF, 0xB39DFF), selection: dyn(0x6D3FF0, 0x5B34CC),
      highlight: dyn(0x2DD4BF, 0x5EEAD4), onHighlight: dyn(0x053B34, 0x053B34), hunk: dyn(0xEFEAFB, 0x231D38)),
  ]

  private static let defaultsKey = "themeID"
  /// Index order the first versions stored the scheme in (`theme` key), kept to migrate that setting.
  private static let legacyOrder = ["grove", "lagoon", "meadow", "sunset", "violet"]

  /// The selected scheme; Lagoon until the user picks another.
  static var index: Int {
    let defaults = UserDefaults.standard
    if let id = defaults.string(forKey: defaultsKey), let found = palettes.firstIndex(where: { $0.id == id }) {
      return found
    }
    if defaults.object(forKey: "theme") != nil {
      let legacy = defaults.integer(forKey: "theme")
      defaults.removeObject(forKey: "theme")
      if legacyOrder.indices.contains(legacy) { defaults.set(legacyOrder[legacy], forKey: defaultsKey) }
      if let id = defaults.string(forKey: defaultsKey), let found = palettes.firstIndex(where: { $0.id == id }) { return found }
    }
    return 0
  }
  static var palette: Palette { palettes[index] }

  static var accent: NSColor { palette.accent }
  static var selection: NSColor { palette.selection }
  static var highlight: NSColor { palette.highlight }
  static var onHighlight: NSColor { palette.onHighlight }
  static var hunkBackground: NSColor { palette.hunk }

  // MARK: diff colours (semantic, the same in every scheme)

  static let addBackground = dyn(0xE3F6E8, 0x15301E)
  static let removeBackground = dyn(0xFCE8E8, 0x3A1B1F)
  static let addGutter = dyn(0xCDEDD6, 0x1E4A2D)
  static let removeGutter = dyn(0xF8D2D2, 0x5A2429)

  static func color(for kind: ChangeKind) -> NSColor {
    switch kind {
    case .added, .copied: return dyn(0x1B8A5A, 0x4CD9A0)
    case .deleted: return dyn(0xC23B3B, 0xFF7A7A)
    case .renamed: return dyn(0x2F6FD0, 0x7AB0FF)
    case .untracked: return dyn(0x6B7C74, 0x9DB0A7)
    case .conflicted: return dyn(0xB03BB0, 0xE58AE5)
    case .modified, .typeChanged: return dyn(0xB7791F, 0xF0B84C)
    }
  }

  // MARK: history list colours

  static let link = dyn(0x1A6FE0, 0x6CB2FF)

  /// Colour of a conventional-commit type (`feat`, `fix`, …); nil for anything else.
  static func commitTypeColor(_ type: String) -> NSColor? {
    switch type.lowercased() {
    case "feat", "feature": return dyn(0x1B8A5A, 0x4CD9A0)
    case "fix", "bugfix", "hotfix": return dyn(0xC23B3B, 0xFF7A7A)
    case "docs": return dyn(0x2F6FD0, 0x7AB0FF)
    case "refactor": return dyn(0x8E4EC6, 0xC792EA)
    case "perf": return dyn(0x0E8F9B, 0x4DD0E1)
    case "test", "tests": return dyn(0xB7791F, 0xF0B84C)
    case "revert": return dyn(0xD9631E, 0xFFA066)
    case "chore", "build", "ci", "style", "deps": return dyn(0x6B7C74, 0x9DB0A7)
    default: return nil
    }
  }

  private static var authorColors: [String: NSColor] = [:]

  /// Gives every author a colour of their own: hues step by the golden angle, so even many authors stay apart.
  /// Call with the authors in log order so a repo always gets the same colours.
  @MainActor
  static func registerAuthors(_ names: [String]) {
    for name in names where authorColors[name] == nil {
      let hue = (CGFloat(authorColors.count) * 0.381966).truncatingRemainder(dividingBy: 1)
      authorColors[name] = NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return NSColor(hue: hue, saturation: dark ? 0.5 : 0.7, brightness: dark ? 0.88 : 0.62, alpha: 1)
      }
    }
  }

  @MainActor
  static func authorColor(_ name: String) -> NSColor {
    registerAuthors([name])
    return authorColors[name] ?? .secondaryLabelColor
  }

  // MARK: switching

  static let didChange = Notification.Name("Theme.didChange")

  @MainActor
  static func select(_ newIndex: Int) {
    UserDefaults.standard.set(palettes[newIndex].id, forKey: defaultsKey)
    for window in NSApp.windows { window.contentView.map(refresh) }
    NotificationCenter.default.post(name: didChange, object: nil)
  }

  /// Redraws everything that cached or draws a palette colour; table views re-run their cell setup
  /// (keeping the selection).
  @MainActor
  private static func refresh(_ view: NSView) {
    if let table = view as? NSTableView, table.numberOfRows > 0 {
      table.reloadData(forRowIndexes: IndexSet(0..<table.numberOfRows), columnIndexes: IndexSet(integer: 0))
    }
    view.needsDisplay = true
    view.subviews.forEach(refresh)
  }

  private static func dyn(_ light: UInt32, _ dark: UInt32) -> NSColor {
    NSColor(name: nil) { appearance in
      appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(hex: dark) : NSColor(hex: light)
    }
  }
}

extension NSColor {
  convenience init(hex: UInt32) {
    self.init(
      srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}
