import AppKit

final class SidebarCellView: NSTableCellView {
  private let iconView = NSImageView()
  private let title = NSTextField(labelWithString: "")
  private let detail = NSTextField(labelWithString: "")
  private var badge = 0

  override var isFlipped: Bool { true }

  override init(frame: NSRect) {
    super.init(frame: frame)
    for label in [title, detail] {
      label.lineBreakMode = .byTruncatingTail
      addSubview(label)
    }
    detail.font = .systemFont(ofSize: 11)
    detail.textColor = .tertiaryLabelColor
    addSubview(iconView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func configure(_ item: SidebarItem) {
    badge = 0
    detail.stringValue = ""
    title.stringValue = item.title
    title.font = .systemFont(ofSize: 13)
    title.textColor = .labelColor
    iconView.isHidden = false
    iconView.contentTintColor = .secondaryLabelColor
    var symbol = "arrow.triangle.branch"

    switch item.kind {
    case .folder(let count):
      title.stringValue = item.title.uppercased()
      title.font = .systemFont(ofSize: 11, weight: .semibold)
      title.textColor = .secondaryLabelColor
      detail.stringValue = "\(count)"
      iconView.isHidden = true
    case .worktree(let worktree):
      // Workspaces are directories; branches are refs — different icons so they never blur together.
      symbol = worktree.isMain ? "house.fill" : "folder.fill"
      iconView.contentTintColor = Theme.accent
      detail.stringValue = worktree.folderName
      badge = worktree.changeCount
    case .branch(let branch):
      symbol = branch.isRemote ? "cloud" : "arrow.triangle.branch"
      if let path = branch.worktreePath { detail.stringValue = (path as NSString).lastPathComponent }
    case .message:
      symbol = "exclamationmark.triangle"
      title.textColor = .secondaryLabelColor
    }
    iconView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    needsLayout = true
    needsDisplay = true
  }

  override func layout() {
    super.layout()
    let pillWidth: CGFloat = badge > 0 ? pillSize.width + 6 : 0
    let iconWidth: CGFloat = iconView.isHidden ? 0 : 22
    iconView.frame = NSRect(x: 0, y: (bounds.height - 16) / 2, width: 16, height: 16)
    title.sizeToFit()
    detail.sizeToFit()
    let available = bounds.width - iconWidth - pillWidth
    let titleWidth = min(title.frame.width, max(40, available))
    title.frame = NSRect(x: iconWidth, y: (bounds.height - title.frame.height) / 2, width: titleWidth, height: title.frame.height)
    let detailX = title.frame.maxX + 6
    detail.frame = NSRect(
      x: detailX, y: (bounds.height - detail.frame.height) / 2,
      width: max(0, bounds.width - pillWidth - detailX), height: detail.frame.height)
    detail.isHidden = detail.frame.width < 24
  }

  private var pillSize: NSSize {
    let size = ("\(badge)" as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 11, weight: .semibold)])
    return NSSize(width: max(18, size.width + 10), height: 16)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard badge > 0 else { return }
    let size = pillSize
    let pill = NSRect(x: bounds.width - size.width, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
    Theme.highlight.setFill()
    NSBezierPath(roundedRect: pill, xRadius: 8, yRadius: 8).fill()
    let attributes: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: Theme.onHighlight,
    ]
    let text = "\(badge)" as NSString
    let textSize = text.size(withAttributes: attributes)
    text.draw(at: NSPoint(x: pill.midX - textSize.width / 2, y: pill.midY - textSize.height / 2), withAttributes: attributes)
  }
}
