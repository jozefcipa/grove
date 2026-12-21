import AppKit

struct FileSection: Equatable {
  let title: String
  let files: [FileChange]
  /// Bulk action label ("Stage All"); nil for none.
  let actionTitle: String?
}

/// Sectioned list of changed files, shared by the working-tree view and the commit view.
final class FileListViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
  var onSelect: ((FileChange?) -> Void)?
  /// Per-file stage/unstage button; nil hides the buttons (read-only commit view).
  var onToggle: ((FileChange) -> Void)?
  var onSectionAction: ((Int) -> Void)?
  var emptyText = "No changes" { didSet { empty.stringValue = emptyText } }

  private enum Item {
    case header(Int, FileSection)
    case file(FileChange)
  }

  private let table = FileTableView()
  private let empty = NSTextField(labelWithString: "No changes")
  private var items: [Item] = []
  private var sections: [FileSection] = []
  private var programmatic = false

  override func loadView() {
    let column = NSTableColumn(identifier: .init("file"))
    table.addTableColumn(column)
    table.headerView = nil
    table.style = .inset
    table.rowHeight = 26
    table.usesAutomaticRowHeights = false
    table.dataSource = self
    table.delegate = self
    table.onSpace = { [weak self] in self?.toggleSelected() }

    let scroll = NSScrollView()
    scroll.documentView = table
    scroll.hasVerticalScroller = true
    scroll.drawsBackground = false

    empty.font = .systemFont(ofSize: 13)
    empty.textColor = .tertiaryLabelColor

    let root = NSView()
    for subview in [scroll, empty] {
      subview.translatesAutoresizingMaskIntoConstraints = false
      root.addSubview(subview)
    }
    NSLayoutConstraint.activate([
      scroll.topAnchor.constraint(equalTo: root.topAnchor),
      scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor),
      scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor),
      scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
      empty.centerXAnchor.constraint(equalTo: root.centerXAnchor),
      empty.centerYAnchor.constraint(equalTo: root.centerYAnchor),
    ])
    root.widthAnchor.constraint(greaterThanOrEqualToConstant: 240).isActive = true
    view = root
  }

  func setSections(_ newSections: [FileSection], selected: FileChange?) {
    let visible = newSections.filter { !$0.files.isEmpty }
    if visible != sections {
      sections = visible
      items = visible.enumerated().flatMap { index, section in
        [Item.header(index, section)] + section.files.map(Item.file)
      }
      programmatic = true
      table.reloadData()
      programmatic = false
    }
    empty.isHidden = !items.isEmpty
    select(selected)
  }

  func select(_ change: FileChange?) {
    let row = items.firstIndex { if case .file(let f) = $0 { return f.id == change?.id }; return false }
    programmatic = true
    if let row { table.selectRowIndexes([row], byExtendingSelection: false) } else { table.deselectAll(nil) }
    programmatic = false
  }

  /// Space stages/unstages the selected file.
  private func toggleSelected() {
    guard let onToggle, table.selectedRow >= 0, case .file(let change) = items[table.selectedRow] else { return }
    onToggle(change)
  }

  // MARK: table

  func numberOfRows(in tableView: NSTableView) -> Int { items.count }

  func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
    if case .file = items[row] { return ThemedRowView() }
    return nil
  }

  func tableView(_ tableView: NSTableView, isGroupRow row: Int) -> Bool {
    if case .header = items[row] { return true }
    return false
  }

  func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
    if case .file = items[row] { return true }
    return false
  }

  func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
    if case .header = items[row] { return 28 }
    return 26
  }

  func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
    switch items[row] {
    case .header(let index, let section):
      let id = NSUserInterfaceItemIdentifier("header")
      let view = tableView.makeView(withIdentifier: id, owner: self) as? FileSectionHeaderView ?? {
        let created = FileSectionHeaderView()
        created.identifier = id
        return created
      }()
      view.configure(section)
      view.onAction = { [weak self] in self?.onSectionAction?(index) }
      return view
    case .file(let change):
      let id = NSUserInterfaceItemIdentifier("file")
      let view = tableView.makeView(withIdentifier: id, owner: self) as? FileRowView ?? {
        let created = FileRowView()
        created.identifier = id
        return created
      }()
      view.configure(change, showsButton: onToggle != nil)
      view.onToggle = { [weak self] in self?.onToggle?(change) }
      return view
    }
  }

  func tableViewSelectionDidChange(_ notification: Notification) {
    guard !programmatic else { return }
    if table.selectedRow >= 0, case .file(let change) = items[table.selectedRow] {
      onSelect?(change)
    } else {
      onSelect?(nil)
    }
  }
}

final class FileTableView: NSTableView {
  var onSpace: (() -> Void)?

  override func keyDown(with event: NSEvent) {
    if event.charactersIgnoringModifiers == " ", event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
      onSpace?()
    } else {
      super.keyDown(with: event)
    }
  }
}
