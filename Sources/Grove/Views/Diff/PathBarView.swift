import AppKit

/// Strip above a diff showing which file it is: `folder/` dimmed, file name emphasised.
final class PathBarView: NSView {
  static let height: CGFloat = 30
  private let label = NSTextField(labelWithString: "")

  var change: FileChange? {
    didSet { label.attributedStringValue = change.map(Self.title) ?? NSAttributedString() }
  }

  override init(frame: NSRect) {
    super.init(frame: frame)
    label.lineBreakMode = .byTruncatingMiddle
    label.translatesAutoresizingMaskIntoConstraints = false
    addSubview(label)
    NSLayoutConstraint.activate([
      label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
      label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
      label.centerYAnchor.constraint(equalTo: centerYAnchor),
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
