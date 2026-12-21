import AppKit

/// The only layout: history list on top ("Changes" always first for a workspace),
/// files and diff of the selected row below.
final class HistoryViewController: NSSplitViewController, NSTableViewDataSource, NSTableViewDelegate {
  private let model: RepoModel
  private let detail: DetailViewController
  private let table = HistoryTableView()
  /// Shown only for a workspace that is not on the base branch; unchecked = full history.
  private let scopeToggle = NSButton(checkboxWithTitle: "", target: nil, action: nil)
  private let scopeBar = NSView()
  private var onlyWorkspaceCommits = true
  /// Base branch while the "only this workspace" filter is in effect.
  private var scopeBase: String?
  private var logLoaded = false
  private let changesRow = ChangesRowView()
  private let scroll = NSScrollView()
  private let emptyTitle = NSTextField(labelWithString: "No new work in the workspace")
  private let emptyDetail = NSTextField(labelWithString: "")
  private lazy var emptyState = NSStackView(views: [emptyTitle, emptyDetail])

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
    scroll.documentView = table
    scroll.hasVerticalScroller = true
    scroll.drawsBackground = false
    scopeToggle.target = self
    scopeToggle.action = #selector(scopeToggled)
    scopeToggle.controlSize = .small
    scopeToggle.translatesAutoresizingMaskIntoConstraints = false
    scopeBar.addSubview(scopeToggle)
    NSLayoutConstraint.activate([
      scopeBar.heightAnchor.constraint(equalToConstant: 26),
      scopeToggle.leadingAnchor.constraint(equalTo: scopeBar.leadingAnchor, constant: 14),
      scopeToggle.centerYAnchor.constraint(equalTo: scopeBar.centerYAnchor),
    ])
    changesRow.onClick = { [weak self] in self?.selectChanges() }
    let stack = NSStackView(views: [scopeBar, changesRow, scroll])
    stack.orientation = .vertical
    stack.alignment = .width
    stack.spacing = 0
    stack.edgeInsets = NSEdgeInsets(top: 6, left: 0, bottom: 0, right: 0)
    table.backgroundColor = .clear  // the list slides under the Changes row's lower edge without painting over it
    stack.setCustomSpacing(-6, after: changesRow)  // cancels the inset table's top padding
    stack.translatesAutoresizingMaskIntoConstraints = false
    // The window content reaches under the title bar: stay below it.
    let container = NSView()
    container.addSubview(stack)
    let safe = container.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: safe.topAnchor),
      stack.bottomAnchor.constraint(equalTo: container.bottomAnchor),
      stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
    ])
    emptyTitle.font = .systemFont(ofSize: 14, weight: .semibold)
    emptyTitle.textColor = .secondaryLabelColor
    emptyDetail.font = .systemFont(ofSize: 12)
    emptyDetail.textColor = .tertiaryLabelColor
    emptyState.orientation = .vertical
    emptyState.spacing = 4
    emptyState.isHidden = true
    emptyState.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(emptyState)
    NSLayoutConstraint.activate([
      emptyState.centerXAnchor.constraint(equalTo: container.centerXAnchor),
      emptyState.topAnchor.constraint(equalTo: changesRow.bottomAnchor, constant: 40),
    ])
    let top = NSViewController()
    top.view = container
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
    var base: String?
    switch model.selection {
    case .worktree(let path)?:
      worktree = model.worktree(path: path)
      // On a feature branch, `main..HEAD` leaves out everything that is already on main.
      base = Self.baseBranch(for: worktree, in: model.snapshot)
      let ref = base.map { onlyWorkspaceCommits ? "\($0)..HEAD" : "HEAD" } ?? "HEAD"
      newSource = worktree == nil ? nil : HistorySource(ref: ref, dir: path)
    case .branch(let ref)?:
      worktree = nil
      newSource = HistorySource(ref: ref, dir: model.repoID)
    case nil:
      worktree = nil
      newSource = nil
    }
    scopeBar.isHidden = base == nil
    scopeBase = onlyWorkspaceCommits ? base : nil
    scopeToggle.title = "Show only this workspace work"
    scopeToggle.toolTip = "Hide the commits that are already on \(base ?? "main")"
    scopeToggle.state = onlyWorkspaceCommits ? .on : .off
    if newSource != source {
      source = newSource
      commits = []
      logLoaded = false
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
      guard token == logToken, let loaded, loaded != commits || !logLoaded else { return }
      logLoaded = true
      commits = loaded
      Theme.registerAuthors(loaded.map(\.author))
      rebuildRows()
    }
  }

  /// `main` (or `master`) when `worktree` is on some other branch; nil = no filtering applies.
  private static func baseBranch(for worktree: Worktree?, in snapshot: RepoSnapshot) -> String? {
    guard let current = worktree?.branch else { return nil }
    let base = snapshot.branches.first { !$0.isRemote && ($0.name == "main" || $0.name == "master") }?.name
    return base == current ? nil : base
  }

  @objc private func scopeToggled() {
    onlyWorkspaceCommits = scopeToggle.state == .on
    update()
  }

  /// Re-runs the cell setup of the visible rows (link settings changed).
  private func reloadRows() {
    guard isViewLoaded, !rows.isEmpty else { return }
    table.reloadData(forRowIndexes: IndexSet(0..<rows.count), columnIndexes: IndexSet(integer: 0))
  }

  private func rebuildRows() {
    let fresh = commits.map(HistoryRow.commit)
    let key = HistoryRow.changesKey

    // With the filter on and nothing ahead of the base, an empty state replaces the list.
    let empty = scopeBase != nil && logLoaded && commits.isEmpty
    scroll.isHidden = empty
    emptyState.isHidden = !empty
    emptyDetail.stringValue = "Workspace is on par with \(scopeBase ?? "main")."
    changesRow.isHidden = worktree == nil
    changesRow.configure(fileCount: worktree?.changeCount ?? 0, links: model.links)

    programmatic = true
    if fresh != rows {
      rows = fresh
      table.reloadData()
    }
    // Keep the selection by key; otherwise Changes for a workspace, the first commit for a branch.
    var selected = selectedKey
    if selected == nil || (selected == key ? worktree == nil : !rows.contains { $0.key == selected }) {
      selected = worktree != nil ? key : rows.first?.key
    }
    selectedKey = selected
    changesRow.isSelected = selected == key
    if let index = rows.firstIndex(where: { $0.key == selected }) {
      if table.selectedRow != index { table.selectRowIndexes([index], byExtendingSelection: false) }
    } else {
      table.deselectAll(nil)
    }
    programmatic = false
    if selected == nil { detail.clear() }
    showSelected()
  }

  private func selectChanges() {
    guard worktree != nil, selectedKey != HistoryRow.changesKey else { return }
    selectedKey = HistoryRow.changesKey
    changesRow.isSelected = true
    programmatic = true
    table.deselectAll(nil)
    programmatic = false
    showSelected()
  }

  private func showSelected() {
    guard let source else { return }
    if selectedKey == HistoryRow.changesKey {
      if let worktree { detail.showWorkingTree(worktree) }
    } else if case .commit(let commit)? = rows.first(where: { $0.key == selectedKey }) {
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
    changesRow.isSelected = false
    selectedKey = rows[table.selectedRow].key
    showSelected()
  }
}
