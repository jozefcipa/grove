import AppKit

/// A recent repository in the wizard: highlights on hover and offers an ✕ to forget it.
final class RecentCellView: NSTableCellView {
  var onRemove: (() -> Void)?

  private let name = NSTextField(labelWithString: "")
  private let location = NSTextField(labelWithString: "")
  private let removeButton = NSButton()
  private var hovered = false {
    didSet {
      removeButton.isHidden = !hovered
      needsDisplay = true
    }
  }

  override init(frame: NSRect) {
    super.init(frame: frame)
    name.font = .systemFont(ofSize: 14, weight: .medium)
    location.font = .systemFont(ofSize: 11)
    location.textColor = .secondaryLabelColor
    location.lineBreakMode = .byTruncatingHead

    removeButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Remove from recent")
    removeButton.isBordered = false
    removeButton.contentTintColor = .secondaryLabelColor
    removeButton.toolTip = "Remove from recent"
    removeButton.target = self
    removeButton.action = #selector(removeClicked)
    removeButton.isHidden = true

    let stack = NSStackView(views: [name, location])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 1
    for subview in [stack, removeButton] {
      subview.translatesAutoresizingMaskIntoConstraints = false
      addSubview(subview)
    }
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
      stack.trailingAnchor.constraint(lessThanOrEqualTo: removeButton.leadingAnchor, constant: -8),
      stack.centerYAnchor.constraint(equalTo: centerYAnchor),
      removeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
      removeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
      removeButton.widthAnchor.constraint(equalToConstant: 18),
      removeButton.heightAnchor.constraint(equalToConstant: 18),
    ])
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func configure(path: String) {
    name.stringValue = (path as NSString).lastPathComponent
    location.stringValue = (path as NSString).deletingLastPathComponent.abbreviatingHome
    hovered = false
  }

  @objc private func removeClicked() { onRemove?() }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(NSTrackingArea(
      rect: .zero, options: [.mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect], owner: self))
  }

  override func mouseEntered(with event: NSEvent) { hovered = true }
  override func mouseExited(with event: NSEvent) { hovered = false }
  override func cursorUpdate(with event: NSEvent) { NSCursor.pointingHand.set() }

  /// Rows move under a still mouse while scrolling, which sends no enter/exit events.
  func refreshHover() {
    guard let window else { return }
    let inside = bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
    hovered = inside
    if inside { NSCursor.pointingHand.set() }
  }

  override func draw(_ dirtyRect: NSRect) {
    guard hovered else { return }
    Theme.accent.withAlphaComponent(0.14).setFill()
    NSBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 1), xRadius: 8, yRadius: 8).fill()
  }
}
