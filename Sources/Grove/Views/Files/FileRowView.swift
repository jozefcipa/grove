import AppKit

/// A changed file: status badge, name, folder, and a stage/unstage button.
final class FileRowView: NSTableCellView {
  private var change: FileChange?
  private let button = NSButton()
  var onToggle: (() -> Void)?

  override var isFlipped: Bool { true }
  override var backgroundStyle: NSView.BackgroundStyle { didSet { needsDisplay = true } }

  override init(frame: NSRect) {
    super.init(frame: frame)
    button.isBordered = false
    button.target = self
    button.action = #selector(clicked)
    addSubview(button)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func configure(_ change: FileChange, showsButton: Bool) {
    self.change = change
    button.isHidden = !showsButton
    let symbol = change.staged ? "minus.circle" : "plus.circle"
    button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    button.toolTip = change.staged ? "Unstage" : "Stage"
    needsDisplay = true
  }

  @objc private func clicked() { onToggle?() }

  override func layout() {
    super.layout()
    button.frame = NSRect(x: bounds.width - 30, y: (bounds.height - 22) / 2, width: 22, height: 22)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let change else { return }
    let selected = backgroundStyle == .emphasized
    let primary: NSColor = selected ? .alternateSelectedControlTextColor : .labelColor
    let secondary: NSColor = selected ? .alternateSelectedControlTextColor.withAlphaComponent(0.7) : .secondaryLabelColor
    button.contentTintColor = selected ? .alternateSelectedControlTextColor : .secondaryLabelColor

    // Badge
    let badge = NSRect(x: 10, y: (bounds.height - 16) / 2, width: 16, height: 16)
    let color = Theme.color(for: change.kind)
    (selected ? NSColor.white.withAlphaComponent(0.25) : color.withAlphaComponent(0.18)).setFill()
    NSBezierPath(roundedRect: badge, xRadius: 4, yRadius: 4).fill()
    let letter = change.kind.rawValue as NSString
    let letterAttributes: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: 10, weight: .bold), .foregroundColor: selected ? primary : color,
    ]
    let letterSize = letter.size(withAttributes: letterAttributes)
    letter.draw(
      at: NSPoint(x: badge.midX - letterSize.width / 2, y: badge.midY - letterSize.height / 2),
      withAttributes: letterAttributes)

    // Name, then folder in dim text
    let name = (change.path as NSString).lastPathComponent as NSString
    let folder = (change.path as NSString).deletingLastPathComponent
    let nameAttributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: primary]
    let nameSize = name.size(withAttributes: nameAttributes)
    let rightLimit = button.isHidden ? bounds.width - 8 : bounds.width - 36
    let textX: CGFloat = 34
    let y = (bounds.height - nameSize.height) / 2
    name.draw(
      in: NSRect(x: textX, y: y, width: min(nameSize.width, rightLimit - textX), height: nameSize.height),
      withAttributes: truncating(nameAttributes))
    let folderX = textX + nameSize.width + 6
    if !folder.isEmpty, folderX < rightLimit - 20 {
      let folderAttributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: secondary]
      (folder as NSString).draw(
        in: NSRect(x: folderX, y: y + 1, width: rightLimit - folderX, height: nameSize.height),
        withAttributes: truncating(folderAttributes, mode: .byTruncatingHead))
    }
  }

  private func truncating(
    _ attributes: [NSAttributedString.Key: Any], mode: NSLineBreakMode = .byTruncatingMiddle
  ) -> [NSAttributedString.Key: Any] {
    let style = NSMutableParagraphStyle()
    style.lineBreakMode = mode
    return attributes.merging([.paragraphStyle: style]) { $1 }
  }
}

/// "STAGED CHANGES · 3" with an optional "Unstage All" button on the right.
final class FileSectionHeaderView: NSTableCellView {
  private let title = NSTextField(labelWithString: "")
  private let button = NSButton()
  var onAction: (() -> Void)?

  override init(frame: NSRect) {
    super.init(frame: frame)
    title.font = .systemFont(ofSize: 11, weight: .semibold)
    title.textColor = .secondaryLabelColor
    title.lineBreakMode = .byTruncatingTail
    title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    button.setContentCompressionResistancePriority(.required, for: .horizontal)
    button.isBordered = false
    button.target = self
    button.action = #selector(clicked)
    for subview in [title, button] {
      subview.translatesAutoresizingMaskIntoConstraints = false
      addSubview(subview)
    }
    NSLayoutConstraint.activate([
      title.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
      title.centerYAnchor.constraint(equalTo: centerYAnchor),
      title.trailingAnchor.constraint(lessThanOrEqualTo: button.leadingAnchor, constant: -10),
      button.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
      button.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func configure(_ section: FileSection) {
    title.stringValue = "\(section.title.uppercased()) · \(section.files.count)"
    button.isHidden = section.actionTitle == nil
    button.attributedTitle = NSAttributedString(
      string: section.actionTitle ?? "",
      attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: Theme.accent])
  }

  @objc private func clicked() { onAction?() }
}
