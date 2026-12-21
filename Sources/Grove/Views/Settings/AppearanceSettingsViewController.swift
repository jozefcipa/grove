import AppKit

/// Settings → Appearance: colour scheme and light/dark mode.
final class AppearanceSettingsViewController: NSViewController {
  private var cards: [ThemeCardView] = []
  private let modeControl = NSSegmentedControl()

  override func loadView() {
    preferredContentSize = NSSize(width: 520, height: 470)

    cards = Theme.palettes.indices.map { index in
      let card = ThemeCardView(index: index)
      card.onClick = { [weak self] in
        Theme.select(index)
        self?.syncSelection()
      }
      return card
    }
    modeControl.segmentCount = AppearanceMode.allCases.count
    modeControl.trackingMode = .selectOne
    for (index, mode) in AppearanceMode.allCases.enumerated() {
      modeControl.setLabel(mode.title, forSegment: index)
      modeControl.setWidth(90, forSegment: index)
    }
    modeControl.target = self
    modeControl.action = #selector(modeChanged)

    let stack = NSStackView(views: [heading("Color scheme")] + cards + [heading("Mode"), modeControl])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 10
    stack.setCustomSpacing(22, after: cards.last!)
    stack.edgeInsets = NSEdgeInsets(top: 24, left: 28, bottom: 24, right: 28)
    for card in cards { card.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -56).isActive = true }
    view = stack
    syncSelection()
    NotificationCenter.default.addObserver(forName: Theme.didChange, object: nil, queue: .main) { [weak self] _ in
      self?.syncSelection()
    }
  }

  private func heading(_ text: String) -> NSTextField {
    let label = NSTextField(labelWithString: text.uppercased())
    label.font = .systemFont(ofSize: 11, weight: .semibold)
    label.textColor = .secondaryLabelColor
    return label
  }

  private func syncSelection() {
    for card in cards { card.isSelected = card.index == Theme.index }
    modeControl.selectedSegment = AppearanceMode.allCases.firstIndex(of: AppearanceMode.current) ?? 0
  }

  @objc private func modeChanged() {
    AppearanceMode.set(AppearanceMode.allCases[modeControl.selectedSegment])
  }
}

/// One selectable colour scheme: three swatches, name and a one-line description.
final class ThemeCardView: NSView {
  let index: Int
  var onClick: (() -> Void)?
  var isSelected = false { didSet { needsDisplay = true } }

  init(index: Int) {
    self.index = index
    super.init(frame: .zero)
    heightAnchor.constraint(equalToConstant: 54).isActive = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override var isFlipped: Bool { true }
  override func mouseDown(with event: NSEvent) { onClick?() }

  override func draw(_ dirtyRect: NSRect) {
    let palette = Theme.palettes[index]
    let card = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 10, yRadius: 10)
    NSColor.controlBackgroundColor.setFill()
    card.fill()
    (isSelected ? palette.accent : NSColor.separatorColor).setStroke()
    card.lineWidth = isSelected ? 2 : 1
    card.stroke()

    for (offset, color) in [palette.accent, palette.selection, palette.highlight].enumerated() {
      color.setFill()
      NSBezierPath(ovalIn: NSRect(x: 16 + CGFloat(offset) * 20, y: (bounds.height - 18) / 2, width: 18, height: 18)).fill()
    }
    let parts = palette.name.components(separatedBy: " — ")
    (parts[0] as NSString).draw(
      at: NSPoint(x: 92, y: 11), withAttributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.labelColor])
    if parts.count > 1 {
      (parts[1] as NSString).draw(
        at: NSPoint(x: 92, y: 29), withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
    }
    if isSelected, let check = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)?
      .withSymbolConfiguration(.init(paletteColors: [.white, palette.accent]))
    {
      check.draw(in: NSRect(x: bounds.width - 38, y: (bounds.height - 22) / 2, width: 22, height: 22))
    }
  }
}
