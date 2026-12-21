import AppKit

/// One history row: branch badges, subject (with links), author, date, short hash and — on hover /
/// selection — copy and open-in-browser icons. Drawn by hand and hit-tested by hand: cheap to recycle.
final class CommitRowView: NSTableCellView {
  private enum Icon { case copy, open }

  private var row: HistoryRow?
  private var resolver: LinkResolver?
  private var links: [LinkMatch] = []
  private var hoveredLink: Int?
  private var hoveredIcon: Icon?
  private var copiedUntil = Date.distantPast
  // Geometry of the last draw, used by hit testing.
  private var subjectOrigin: CGFloat = 0
  private var subjectText = NSAttributedString()

  private static let iconSize: CGFloat = 18
  private static let iconsWidth: CGFloat = 52
  private static let dates: RelativeDateTimeFormatter = {
    let formatter = RelativeDateTimeFormatter()
    formatter.unitsStyle = .abbreviated
    return formatter
  }()

  override var isFlipped: Bool { true }
  override var backgroundStyle: NSView.BackgroundStyle { didSet { needsDisplay = true } }

  private var rowIsSelected: Bool { (superview as? NSTableRowView)?.isSelected ?? false }
  private var commit: Commit? {
    if case .commit(let commit)? = row { return commit }
    return nil
  }
  private var openURL: URL? { commit.flatMap { resolver?.commitURL(sha: $0.sha) } }

  func configure(_ row: HistoryRow, links resolver: LinkResolver) {
    self.row = row
    self.resolver = resolver
    links = commit.map { resolver.links(in: $0.subject) } ?? []
    hoveredLink = nil
    hoveredIcon = nil
    needsDisplay = true
  }

  // MARK: geometry

  private func iconRect(_ icon: Icon) -> NSRect {
    let size = Self.iconSize
    let y = (bounds.height - size) / 2
    switch icon {
    case .open: return NSRect(x: bounds.width - 12 - size, y: y, width: size, height: size)
    case .copy: return NSRect(x: bounds.width - 12 - Self.iconsWidth + 4, y: y, width: size, height: size)  // right after the hash
    }
  }

  /// Hovering the hash (or the copy icon beside it) reveals the copy icon.
  private var shaZone: NSRect {
    let sha = NSRect(x: bounds.width - 12 - Self.iconsWidth - 64, y: 0, width: 64, height: bounds.height)
    return sha.union(iconRect(.copy).insetBy(dx: -3, dy: 0))
  }

  private var visibleIcons: [Icon] {
    guard commit != nil else { return [] }
    var icons: [Icon] = []
    if hoveredIcon == .copy || copiedUntil > Date() { icons.append(.copy) }
    if rowIsSelected, openURL != nil { icons.append(.open) }
    return icons
  }

  private func linkRects() -> [NSRect] {
    CommitSubject.linkExtents(in: subjectText, links: links).map {
      NSRect(x: subjectOrigin + $0.lowerBound, y: 0, width: $0.upperBound - $0.lowerBound, height: bounds.height)
    }
  }

  // MARK: drawing

  override func draw(_ dirtyRect: NSRect) {
    guard let row else { return }
    let selected = backgroundStyle == .emphasized
    switch row {
    case .newChanges(let count): drawNewChanges(count, selected: selected)
    case .commit(let commit): drawCommit(commit, selected: selected)
    }
  }

  /// The uncommitted state of the workspace: a highlight pill (grey when clean) plus the number of files.
  private func drawNewChanges(_ count: Int, selected: Bool) {
    let attributes: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
      .foregroundColor: selected ? NSColor.alternateSelectedControlTextColor : (count == 0 ? .secondaryLabelColor : Theme.onHighlight),
    ]
    let label = "Changes" as NSString
    let size = label.size(withAttributes: attributes)
    let pill = NSRect(x: 12, y: (bounds.height - 20) / 2, width: size.width + 18, height: 20)
    (selected ? NSColor.white.withAlphaComponent(0.25) : (count == 0 ? NSColor.labelColor.withAlphaComponent(0.1) : Theme.highlight)).setFill()
    NSBezierPath(roundedRect: pill, xRadius: 10, yRadius: 10).fill()
    label.draw(at: NSPoint(x: pill.minX + 9, y: pill.midY - size.height / 2), withAttributes: attributes)

    let detail = count == 0 ? "Nothing to commit" : "\(count) file\(count == 1 ? "" : "s") not committed"
    drawText(
      detail, in: NSRect(x: pill.maxX + 10, y: 0, width: max(0, bounds.width - pill.maxX - 22), height: bounds.height),
      font: .systemFont(ofSize: 12), color: selected ? .alternateSelectedControlTextColor : .secondaryLabelColor)
  }

  private func drawCommit(_ commit: Commit, selected: Bool) {
    let muted: NSColor = selected ? .alternateSelectedControlTextColor.withAlphaComponent(0.8) : .secondaryLabelColor
    let small = NSFont.systemFont(ofSize: 12)

    // Right-hand columns: author | date | hash (icons reserve the far right)
    var x = bounds.width - 12 - Self.iconsWidth
    let columns: [(String, CGFloat, NSFont, NSColor)] = [
      (commit.shortSHA, 64, NSFont.monospacedSystemFont(ofSize: 12, weight: .regular), selected ? muted : Theme.accent.withAlphaComponent(0.85)),
      (Self.dates.localizedString(for: commit.date, relativeTo: Date()), 70, small, muted),
      (commit.author, 150, small, selected ? muted : Theme.authorColor(commit.author)),
    ]
    for (text, width, font, color) in columns {
      x -= width
      drawText(text, in: NSRect(x: x, y: 0, width: width - 8, height: bounds.height), font: font, color: color)
    }
    let limit = x - 8

    // Branch badges, then the subject
    var left: CGFloat = 12
    for ref in commit.refs {
      let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: selected ? NSColor.alternateSelectedControlTextColor : Theme.accent,
      ]
      let size = (ref as NSString).size(withAttributes: attributes)
      guard left + size.width + 14 < limit * 0.6 else { break }
      let pill = NSRect(x: left, y: (bounds.height - 18) / 2, width: size.width + 12, height: 18)
      (selected ? NSColor.white.withAlphaComponent(0.25) : Theme.accent.withAlphaComponent(0.15)).setFill()
      NSBezierPath(roundedRect: pill, xRadius: 9, yRadius: 9).fill()
      (ref as NSString).draw(at: NSPoint(x: pill.minX + 6, y: pill.midY - size.height / 2), withAttributes: attributes)
      left = pill.maxX + 6
    }

    subjectOrigin = left
    subjectText = CommitSubject.attributed(
      commit.subject, links: links, hoveredLink: hoveredLink, selected: selected, font: .systemFont(ofSize: 12))
    let height = subjectText.size().height
    subjectText.draw(
      with: NSRect(x: left, y: (bounds.height - height) / 2, width: max(0, limit - left), height: height),
      options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])

    drawIcons(selected: selected)
  }

  private func drawIcons(selected: Bool) {
    for icon in visibleIcons {
      let rect = iconRect(icon)
      let copied = icon == .copy && copiedUntil > Date()
      if hoveredIcon == icon {
        (selected ? NSColor.white.withAlphaComponent(0.25) : NSColor.labelColor.withAlphaComponent(0.1)).setFill()
        NSBezierPath(roundedRect: rect.insetBy(dx: -2, dy: -2), xRadius: 5, yRadius: 5).fill()
      }
      let name = copied ? "checkmark" : (icon == .copy ? "doc.on.doc" : "arrow.up.right.square")
      let color: NSColor = selected ? .alternateSelectedControlTextColor : (copied ? Theme.accent : .secondaryLabelColor)
      Self.symbol(name, color: color)?.draw(in: rect.insetBy(dx: 2, dy: 2))
    }
  }

  private static func symbol(_ name: String, color: NSColor) -> NSImage? {
    guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
      .withSymbolConfiguration(.init(pointSize: 12, weight: .medium))
    else { return nil }
    return NSImage(size: base.size, flipped: false) { rect in
      base.draw(in: rect)
      color.setFill()
      rect.fill(using: .sourceAtop)
      return true
    }
  }

  private func drawText(_ text: String, in rect: NSRect, font: NSFont, color: NSColor) {
    let style = NSMutableParagraphStyle()
    style.lineBreakMode = .byTruncatingTail
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
    let height = (text as NSString).size(withAttributes: attributes).height
    (text as NSString).draw(
      in: NSRect(x: rect.minX, y: rect.minY + (rect.height - height) / 2, width: rect.width, height: height),
      withAttributes: attributes)
  }

  // MARK: mouse

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(NSTrackingArea(
      rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .cursorUpdate, .activeAlways, .inVisibleRect], owner: self))
  }

  override func layout() {
    super.layout()
    removeAllToolTips()
    addToolTip(shaZone, owner: self, userData: nil)
    addToolTip(iconRect(.open), owner: self, userData: nil)
  }

  @objc func view(_ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData data: UnsafeMutableRawPointer?) -> String {
    if iconRect(.open).contains(point), openURL != nil { return "Open commit on the web" }
    if shaZone.contains(point) { return "Copy short hash" }
    return ""
  }

  private func target(at point: NSPoint) -> (link: Int?, icon: Icon?) {
    guard commit != nil else { return (nil, nil) }
    if shaZone.contains(point) { return (nil, .copy) }
    if rowIsSelected, openURL != nil, iconRect(.open).insetBy(dx: -3, dy: -3).contains(point) { return (nil, .open) }
    return (linkRects().firstIndex { $0.contains(point) }, nil)
  }

  private func updateHover(_ event: NSEvent) {
    let (link, icon) = target(at: convert(event.locationInWindow, from: nil))
    if link != hoveredLink || icon != hoveredIcon {
      hoveredLink = link
      hoveredIcon = icon
      needsDisplay = true
    }
    (link != nil || icon != nil ? NSCursor.pointingHand : NSCursor.arrow).set()
  }

  override func mouseExited(with event: NSEvent) {
    hoveredLink = nil
    hoveredIcon = nil
    needsDisplay = true
  }

  override func mouseMoved(with event: NSEvent) { updateHover(event) }
  override func cursorUpdate(with event: NSEvent) { updateHover(event) }

  /// Called by `HistoryTableView`, which would otherwise treat the click as a row selection.
  /// Returns true when the click hit a link or an icon.
  func handleClick(_ event: NSEvent) -> Bool {
    let (link, icon) = target(at: convert(event.locationInWindow, from: nil))
    if let link {
      NSWorkspace.shared.open(links[link].url)
    } else if let icon {
      perform(icon)
    } else {
      return false
    }
    return true
  }

  private func perform(_ icon: Icon) {
    guard let commit else { return }
    switch icon {
    case .copy:
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(commit.shortSHA, forType: .string)
      copiedUntil = Date().addingTimeInterval(1.2)
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.25) { [weak self] in self?.needsDisplay = true }
      needsDisplay = true
    case .open:
      if let url = openURL { NSWorkspace.shared.open(url) }
    }
  }
}

/// Lets the commit row handle clicks on its links and icons before the table selects the row.
final class HistoryTableView: NSTableView {
  override func mouseDown(with event: NSEvent) {
    let row = row(at: convert(event.locationInWindow, from: nil))
    if row >= 0, let cell = view(atColumn: 0, row: row, makeIfNecessary: false) as? CommitRowView,
      cell.handleClick(event)
    {
      return
    }
    super.mouseDown(with: event)
  }
}
