import AppKit

/// The "Changes" row, pinned above the commit list. Looks like a table row (same cell, same
/// selection highlight) but lives outside the table, so the list below can be hidden when empty.
final class ChangesRowView: ThemedRowView {
  static let height: CGFloat = 28
  /// Where table cells start inside a row (inset-style table: column = width - 32) so both align.
  static let cellInset: CGFloat = 16
  var onClick: (() -> Void)?
  private let cell = CommitRowView()

  override init(frame: NSRect) {
    super.init(frame: frame)
    isEmphasized = true  // ponytail: stays "active" colour when the window is inactive, add a key-window observer if that bothers
    cell.translatesAutoresizingMaskIntoConstraints = false
    addSubview(cell)
    NSLayoutConstraint.activate([
      heightAnchor.constraint(equalToConstant: Self.height),
      cell.topAnchor.constraint(equalTo: topAnchor),
      cell.bottomAnchor.constraint(equalTo: bottomAnchor),
      cell.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.cellInset),
      cell.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.cellInset),
    ])
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func configure(fileCount: Int, links: LinkResolver) {
    cell.configure(.newChanges(fileCount: fileCount), links: links)
  }

  override var isSelected: Bool {
    didSet { cell.backgroundStyle = isSelected ? .emphasized : .normal }
  }

  override func mouseDown(with event: NSEvent) { onClick?() }
}
