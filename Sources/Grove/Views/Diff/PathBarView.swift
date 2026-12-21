import AppKit

/// Strip above a diff showing which file it is: `folder/` dimmed, file name emphasised.
final class PathBarView: NSView {
  static let height: CGFloat = 30
  private let label = NSTextField(labelWithString: "")
  private let scroll = NSScrollView()
  private let content = FlippedView()

  var change: FileChange? {
    didSet {
      label.attributedStringValue = change.map(Self.title) ?? NSAttributedString()
      // Full-length label inside a scroll view: a long path scrolls sideways instead of widening the pane.
      label.sizeToFit()
      let height = Self.height - 1
      label.frame.origin = NSPoint(x: 0, y: ((height - label.frame.height) / 2).rounded())
      content.frame = NSRect(x: 0, y: 0, width: label.frame.width, height: height)
      content.scroll(.zero)
    }
  }

  override init(frame: NSRect) {
    super.init(frame: frame)
    label.lineBreakMode = .byClipping
    label.maximumNumberOfLines = 1
    content.addSubview(label)
    scroll.documentView = content
    scroll.drawsBackground = false
    scroll.hasHorizontalScroller = true
    scroll.autohidesScrollers = true
    scroll.scrollerStyle = .overlay
    scroll.verticalScrollElasticity = .none
    scroll.translatesAutoresizingMaskIntoConstraints = false
    addSubview(scroll)
    NSLayoutConstraint.activate([
      scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
      scroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
      scroll.topAnchor.constraint(equalTo: topAnchor),
      scroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -1),  // keep the separator line
    ])
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override func draw(_ dirtyRect: NSRect) {
    NSColor.windowBackgroundColor.setFill()
    bounds.fill()
    NSColor.separatorColor.setFill()
    NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
  }

  private static func title(_ change: FileChange) -> NSAttributedString {
    let text = NSMutableAttributedString()
    func append(path: String) {
      let folder = (path as NSString).deletingLastPathComponent
      if !folder.isEmpty {
        text.append(NSAttributedString(
          string: folder + "/", attributes: [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.secondaryLabelColor]))
      }
      text.append(NSAttributedString(
        string: (path as NSString).lastPathComponent,
        attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor.labelColor]))
    }
    if let old = change.oldPath {
      append(path: old)
      text.append(NSAttributedString(string: "  →  ", attributes: [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.tertiaryLabelColor]))
    }
    append(path: change.path)
    return text
  }
}

private final class FlippedView: NSView {
  override var isFlipped: Bool { true }
}
