import AppKit

/// The only layout: history list on top ("New changes" first when the workspace is dirty),
/// files and diff of the selected row below.
final class HistoryViewController: NSSplitViewController, NSTableViewDataSource, NSTableViewDelegate {
  private let model: RepoModel
  private let detail: DetailViewController
  private let table = HistoryTableView()

  private var source: HistorySource?
  private var worktree: Worktree?
  private var commits: [Commit] = []
  private var rows: [HistoryRow] = []
  private var selectedKey: String?
  private var logToken = 0
  private var programmatic = false

  init(model: RepoModel) {
    self.model = model
    detail = DetailViewController(model: model)
    super.init(nibName: nil, bundle: nil)
    model.observe { [weak self] event in
      switch event {
      case .repo: break
      case .links: self?.reloadRows()
      case .selection, .tick: self?.update()
      }
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override func viewDidLoad() {
    super.viewDidLoad()
    splitView.isVertical = false
    splitView.autosaveName = "history.split"

    let column = NSTableColumn(identifier: .init("commit"))
    table.addTableColumn(column)
    table.headerView = nil
    table.style = .inset
    table.rowHeight = 26
    table.usesAlternatingRowBackgroundColors = true
    table.dataSource = self
    table.delegate = self
    let scroll = NSScrollView()
    scroll.documentView = table
    scroll.hasVerticalScroller = true
    scroll.drawsBackground = false
    let top = NSViewController()
    top.view = scroll
    let topItem = NSSplitViewItem(viewController: top)
    topItem.minimumThickness = 120
    addSplitViewItem(topItem)

    let bottomItem = NSSplitViewItem(viewController: detail)
    bottomItem.minimumThickness = 160
    addSplitViewItem(bottomItem)
  }

  // MARK: updating

  /// Called on every model update. Commits are immutable, so only the log itself is re-read.
  private func update() {
    guard isViewLoaded else { return }
    let newSource: HistorySource?
    switch model.selection {
    case .worktree(let path)?:
      worktree = model.worktree(path: path)
      newSource = worktree == nil ? nil : HistorySource(ref: "HEAD", dir: path)
    case .branch(let ref)?:
      worktree = nil
      newSource = HistorySource(ref: ref, dir: model.repoID)
    case nil:
      worktree = nil
      newSource = nil
    }
    if newSource != source {
      source = newSource
      commits = []
      rows = []
      selectedKey = nil
      table.reloadData()
      detail.clear()
    }
    rebuildRows()
    guard let source else { return }

    logToken += 1
    let token = logToken
    Task { @MainActor in
      let loaded = try? await Git.log(ref: source.ref, in: source.dir)
      guard token == logToken, let loaded, loaded != commits else { return }
      commits = loaded
      Theme.registerAuthors(loaded.map(\.author))
      rebuildRows()
    }
  }

  /// Re-runs the cell setup of the visible rows (link settings changed).
  private func reloadRows() {
    guard isViewLoaded, !rows.isEmpty else { return }
    table.reloadData(forRowIndexes: IndexSet(0..<rows.count), columnIndexes: IndexSet(integer: 0))
  }

  private func rebuildRows() {
    var fresh: [HistoryRow] = []
    if let worktree, worktree.changeCount > 0 { fresh.append(.newChanges(fileCount: worktree.changeCount)) }
    fresh += commits.map(HistoryRow.commit)

    programmatic = true
    if fresh != rows {
      rows = fresh
      table.reloadData()
    }
    // Keep the selection by key; otherwise the first row (New changes when there are any).
    if let index = rows.firstIndex(where: { $0.key == selectedKey }) ?? (rows.isEmpty ? nil : 0) {
      selectedKey = rows[index].key
      if table.selectedRow != index { table.selectRowIndexes([index], byExtendingSelection: false) }
    } else {
      selectedKey = nil
      table.deselectAll(nil)
      detail.clear()
    }
    programmatic = false
    showSelected()
  }

  private func showSelected() {
    guard let source, let row = rows.first(where: { $0.key == selectedKey }) else { return }
    switch row {
    case .newChanges:
      if let worktree { detail.showWorkingTree(worktree) }
    case .commit(let commit):
      detail.showCommit(commit, dir: source.dir)
    }
  }

  // MARK: table

  func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

  func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
    let id = NSUserInterfaceItemIdentifier("commit")
    let view = tableView.makeView(withIdentifier: id, owner: self) as? CommitRowView ?? {
      let created = CommitRowView()
      created.identifier = id
      return created
    }()
    view.configure(rows[row], links: model.links)
    return view
  }

  func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? { ThemedRowView() }

  func tableViewSelectionDidChange(_ notification: Notification) {
    guard !programmatic, table.selectedRow >= 0 else { return }
    selectedKey = rows[table.selectedRow].key
    showSelected()
  }
}
