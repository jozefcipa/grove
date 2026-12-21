import AppKit

/// One repo: Workspaces, Branches and Remotes folders.
final class SidebarViewController: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate {
  private let model: RepoModel
  private let outline = SidebarOutlineView()
  private var roots: [SidebarItem] = []
  private var syncing = false
  /// Folder open/closed overrides, keyed by item id. Absent = the folder's default.
  private var folderState = UserDefaults.standard.dictionary(forKey: "folderState") as? [String: Bool] ?? [:]

  init(model: RepoModel) {
    self.model = model
    super.init(nibName: nil, bundle: nil)
    model.observe { [weak self] event in
      switch event {
      case .repo: self?.reload()
      case .selection: self?.syncSelection()
      case .tick, .links: break
      }
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override func loadView() {
    let column = NSTableColumn(identifier: .init("sidebar"))
    outline.addTableColumn(column)
    outline.outlineTableColumn = column
    outline.headerView = nil
    outline.style = .sourceList
    outline.rowHeight = 26
    outline.indentationPerLevel = 12
    outline.dataSource = self
    outline.delegate = self
    outline.menuProvider = { [weak self] item in self?.menu(for: item) }

    let scroll = NSScrollView()
    scroll.documentView = outline
    scroll.hasVerticalScroller = true
    scroll.drawsBackground = false

    scroll.translatesAutoresizingMaskIntoConstraints = false
    let root = NSView()
    root.addSubview(scroll)
    NSLayoutConstraint.activate([
      scroll.topAnchor.constraint(equalTo: root.topAnchor),
      scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor),
      scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor),
      scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
    ])
    view = root
    reload()
  }

  // MARK: reload

  private func isOpen(_ item: SidebarItem) -> Bool { folderState[item.id] ?? item.defaultOpen }

  private func reload() {
    syncing = true
    roots = SidebarItem.tree(for: model.snapshot)
    outline.reloadData()
    for folder in roots where folder.isExpandable && isOpen(folder) { outline.expandItem(folder) }
    syncing = false
    syncSelection()
  }

  private func syncSelection() {
    syncing = true
    defer { syncing = false }
    guard let selection = model.selection, let item = find(selection),
      case let row = outline.row(forItem: item), row >= 0
    else {
      outline.deselectAll(nil)
      return
    }
    if outline.selectedRow != row { outline.selectRowIndexes([row], byExtendingSelection: false) }
  }

  private func find(_ selection: Selection) -> SidebarItem? {
    roots.lazy.flatMap(\.children).first { $0.selection == selection }
  }

  // MARK: data source

  func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
    (item as? SidebarItem)?.children.count ?? roots.count
  }

  func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
    (item as? SidebarItem)?.children[index] ?? roots[index]
  }

  func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
    (item as! SidebarItem).isExpandable
  }

  // MARK: delegate

  func outlineView(_ outlineView: NSOutlineView, rowViewForItem item: Any) -> NSTableRowView? {
    let row = ThemedRowView()
    row.horizontalInset = 8
    return row
  }

  func outlineView(_ outlineView: NSOutlineView, shouldSelectItem item: Any) -> Bool {
    (item as! SidebarItem).selection != nil
  }

  func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
    let id = NSUserInterfaceItemIdentifier("cell")
    let cell = outlineView.makeView(withIdentifier: id, owner: self) as? SidebarCellView ?? {
      let created = SidebarCellView()
      created.identifier = id
      return created
    }()
    cell.configure(item as! SidebarItem)
    return cell
  }

  func outlineViewSelectionDidChange(_ notification: Notification) {
    guard !syncing, outline.selectedRow >= 0,
      let item = outline.item(atRow: outline.selectedRow) as? SidebarItem, let selection = item.selection
    else { return }
    model.select(selection)
  }

  func outlineViewItemDidExpand(_ notification: Notification) { remember(notification, open: true) }
  func outlineViewItemDidCollapse(_ notification: Notification) { remember(notification, open: false) }

  private func remember(_ notification: Notification, open: Bool) {
    guard !syncing, let item = notification.userInfo?["NSObject"] as? SidebarItem else { return }
    folderState[item.id] = open
    UserDefaults.standard.set(folderState, forKey: "folderState")
  }

  // MARK: context menu

  private func menu(for item: SidebarItem) -> NSMenu? {
    guard case .worktree(let worktree) = item.kind else { return nil }
    let menu = NSMenu()
    menu.addItem(ClosureMenuItem(title: "Reveal in Finder") {
      NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: worktree.path)])
    })
    menu.addItem(ClosureMenuItem(title: "Copy Path") {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(worktree.path, forType: .string)
    })
    return menu
  }
}

/// Outline view that asks its owner for a context menu for the clicked item.
final class SidebarOutlineView: NSOutlineView {
  var menuProvider: ((SidebarItem) -> NSMenu?)?

  override func menu(for event: NSEvent) -> NSMenu? {
    let row = self.row(at: convert(event.locationInWindow, from: nil))
    guard row >= 0, let item = item(atRow: row) as? SidebarItem else { return nil }
    return menuProvider?(item)
  }
}
