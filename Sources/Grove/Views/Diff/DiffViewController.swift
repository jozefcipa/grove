import AppKit

/// Read-only diff of one file, with an optional stage/unstage button on every hunk.
final class DiffViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
  /// Button title for hunks ("Stage hunk" / "Unstage hunk"); nil hides the buttons.
  var hunkActionTitle: String? { didSet { if oldValue != hunkActionTitle { table.reloadData() } } }
  var onHunkAction: ((Int) -> Void)?

  private let table = NSTableView()
  private let scroll = NSScrollView()
  private let message = NSTextField(labelWithString: "")
  private let pathBar = PathBarView()
  private var pathBarHeight: NSLayoutConstraint!
  private var rows: [DiffRow] = []
  private var shown: FileDiff?
  private var contentWidth: CGFloat = 0

  override func loadView() {
    let column = NSTableColumn(identifier: .init("diff"))
    column.minWidth = 0
    table.addTableColumn(column)
    table.headerView = nil
    table.style = .plain
    table.gridStyleMask = []
    table.intercellSpacing = .zero
    table.selectionHighlightStyle = .none
    table.backgroundColor = .textBackgroundColor
    table.usesAutomaticRowHeights = false
    table.dataSource = self
    table.delegate = self

    scroll.documentView = table
    scroll.hasVerticalScroller = true
    scroll.hasHorizontalScroller = true
    scroll.drawsBackground = true
    scroll.backgroundColor = .textBackgroundColor

    message.font = .systemFont(ofSize: 13)
    message.textColor = .tertiaryLabelColor
    message.alignment = .center

    let root = NSView()
    for subview in [pathBar, scroll, message] {
      subview.translatesAutoresizingMaskIntoConstraints = false
      root.addSubview(subview)
    }
    pathBarHeight = pathBar.heightAnchor.constraint(equalToConstant: 0)
    NSLayoutConstraint.activate([
      pathBar.topAnchor.constraint(equalTo: root.topAnchor),
      pathBar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
      pathBar.trailingAnchor.constraint(equalTo: root.trailingAnchor),
      pathBarHeight,
      scroll.topAnchor.constraint(equalTo: pathBar.bottomAnchor),
      scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor),
      scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor),
      scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
      message.centerXAnchor.constraint(equalTo: root.centerXAnchor),
      message.centerYAnchor.constraint(equalTo: root.centerYAnchor),
    ])
    view = root
    show(nil, placeholder: "")
  }

  override func viewDidLayout() {
    super.viewDidLayout()
    fitColumn()
  }

  /// The file this diff belongs to, shown in the bar above it (nil hides the bar).
  func setPath(_ change: FileChange?) {
    pathBar.change = change
    pathBarHeight.constant = change == nil ? 0 : PathBarView.height
  }

  /// Shows `diff`; a diff equal to the current one is ignored so periodic refreshes keep the scroll position.
  func show(_ diff: FileDiff?, placeholder: String = "Select a file to see its changes") {
    guard diff != shown || diff == nil else { return }
    shown = diff
    guard let diff else {
      rows = []
      message.stringValue = placeholder
      message.isHidden = false
      table.reloadData()
      return
    }
    rows = Self.rows(for: diff)
    message.stringValue = "No changes"
    message.isHidden = !rows.isEmpty

    contentWidth = DiffRowView.textX + CGFloat(diff.longestLine + 8) * Theme.monoAdvance + 24
    let offset = scroll.contentView.bounds.origin
    table.reloadData()
    fitColumn()
    scroll.contentView.scroll(to: offset)
    scroll.reflectScrolledClipView(scroll.contentView)
  }

  private static func rows(for diff: FileDiff) -> [DiffRow] {
    if diff.hunks.isEmpty { return diff.notes.map(DiffRow.note) }
    var rows: [DiffRow] = []
    rows.reserveCapacity(diff.hunks.reduce(0) { $0 + $1.lines.count + 1 })
    for (index, hunk) in diff.hunks.enumerated() {
      rows.append(.hunk(index: index, header: hunk.header))
      rows.append(contentsOf: hunk.lines.map(DiffRow.line))
    }
    return rows
  }

  private func fitColumn() {
    let width = max(contentWidth, scroll.contentSize.width)
    if table.tableColumns[0].width != width { table.tableColumns[0].width = width }
  }

  // MARK: table

  func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

  func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
    if case .hunk = rows[row] { return Theme.hunkHeight }
    return Theme.lineHeight
  }

  func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
    let id = NSUserInterfaceItemIdentifier("row")
    let view = tableView.makeView(withIdentifier: id, owner: self) as? DiffRowView ?? {
      let created = DiffRowView()
      created.identifier = id
      return created
    }()
    let current = rows[row]
    view.configure(current, hunkActionTitle: hunkActionTitle)
    if case .hunk(let index, _) = current {
      view.onHunkAction = { [weak self] in self?.onHunkAction?(index) }
    }
    return view
  }
}
