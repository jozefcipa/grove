import AppKit

/// Bottom half of a repo window: the files of the selected history row next to the diff of the
/// selected file. For "New changes" the lists are live (stage/unstage); for a commit they are read-only.
final class DetailViewController: NSSplitViewController {
  enum Content: Equatable {
    case none
    case workingTree(path: String)
    case commit(sha: String)
  }

  let model: RepoModel
  let files = FileListViewController()
  let diff = DiffViewController()
  var content = Content.none

  // New changes
  var status = WorktreeStatus()
  var current: FileChange?
  var currentIndex = 0
  var currentDiff: FileDiff?
  // Commit
  var commit: Commit?
  var commitDir = ""
  // Late async results are dropped when a newer request has started.
  var diffToken = 0
  var filesToken = 0

  init(model: RepoModel) {
    self.model = model
    super.init(nibName: nil, bundle: nil)
    let list = NSSplitViewItem(sidebarWithViewController: files)
    list.canCollapse = false
    list.minimumThickness = 240
    list.maximumThickness = 520
    list.preferredThicknessFraction = 0.28
    addSplitViewItem(list)
    addSplitViewItem(NSSplitViewItem(viewController: diff))
    splitView.autosaveName = "detail.split"

    files.onSelect = { [weak self] change in self?.didSelect(change) }
    diff.onHunkAction = { [weak self] index in self?.applyHunk(index) }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func clear() {
    content = .none
    diffToken += 1
    filesToken += 1
    files.onToggle = nil
    files.onSectionAction = nil
    files.setSections([], selected: nil)
    diff.hunkActionTitle = nil
    diff.setPath(nil)
    diff.show(nil, placeholder: "")
  }

  // MARK: new changes

  /// Called on every model update while "New changes" is selected; cheap when nothing changed.
  func showWorkingTree(_ worktree: Worktree) {
    if content != .workingTree(path: worktree.path) {
      content = .workingTree(path: worktree.path)
      current = nil
      currentDiff = nil
      files.emptyText = "Working tree clean"
      files.onToggle = { [weak self] change in self?.toggle(change) }
      files.onSectionAction = { [weak self] index in self?.sectionAction(index) }
      files.setSections([], selected: nil)
      diff.show(nil)
    }
    status = worktree.status
    current = resolveSelection()
    files.setSections(sections, selected: current)
    loadWorkingDiff(in: worktree.path)
  }

  var sections: [FileSection] {
    [
      FileSection(title: "Staged", files: status.staged, actionTitle: "Unstage All"),
      FileSection(title: "Unstaged", files: status.unstaged, actionTitle: "Stage All"),
    ]
  }

  /// Keeps the selected file across refreshes. A file that moved between lists (staged/unstaged)
  /// stays selected, one that vanished hands the selection to its neighbour.
  private func resolveSelection() -> FileChange? {
    let all = status.staged + status.unstaged
    if let current {
      if let same = all.first(where: { $0.id == current.id }) { return same }
      if let moved = all.first(where: { $0.path == current.path }) { return moved }
      return all.isEmpty ? nil : all[min(currentIndex, all.count - 1)]
    }
    return all.first
  }

  private func loadWorkingDiff(in path: String) {
    diff.setPath(current)
    guard let change = current else {
      diff.hunkActionTitle = nil
      diff.show(nil, placeholder: status.staged.isEmpty && status.unstaged.isEmpty ? "Nothing to commit" : "Select a file to see its changes")
      return
    }
    currentIndex = (status.staged + status.unstaged).firstIndex { $0.id == change.id } ?? currentIndex
    switch (change.staged, change.kind) {
    case (true, _): diff.hunkActionTitle = "Unstage hunk"
    case (false, .untracked), (false, .conflicted): diff.hunkActionTitle = nil
    default: diff.hunkActionTitle = "Stage hunk"
    }
    diffToken += 1
    let token = diffToken
    Task { @MainActor in
      let result = try? await Git.diff(of: change, in: path)
      guard token == diffToken, let result else { return }
      currentDiff = result
      diff.show(result)
    }
  }

  // MARK: commit

  func showCommit(_ commit: Commit, dir: String) {
    guard content != .commit(sha: commit.sha) else { return }
    content = .commit(sha: commit.sha)
    self.commit = commit
    commitDir = dir
    files.onToggle = nil
    files.onSectionAction = nil
    files.emptyText = "No files"
    files.setSections([], selected: nil)
    diff.hunkActionTitle = nil
    diff.setPath(nil)
    diff.show(nil)

    filesToken += 1
    let token = filesToken
    Task { @MainActor in
      let changes = (try? await Git.files(of: commit, in: dir)) ?? []
      guard token == filesToken else { return }
      let title = changes.count == 1 ? "1 file changed" : "\(changes.count) files changed"
      files.setSections([FileSection(title: title, files: changes, actionTitle: nil)], selected: changes.first)
      didSelect(changes.first)
    }
  }

  private func loadCommitDiff(_ change: FileChange?) {
    diffToken += 1
    let token = diffToken
    diff.setPath(change)
    guard let change, let commit else {
      diff.show(nil)
      return
    }
    Task { @MainActor in
      let result = try? await Git.diff(of: change, in: commit, dir: commitDir)
      guard token == diffToken, let result else { return }
      diff.show(result)
    }
  }

  // MARK: selection

  private func didSelect(_ change: FileChange?) {
    switch content {
    case .workingTree(let path):
      current = change
      currentIndex = change.flatMap { c in (status.staged + status.unstaged).firstIndex { $0.id == c.id } } ?? 0
      currentDiff = nil
      loadWorkingDiff(in: path)
    case .commit:
      loadCommitDiff(change)
    case .none:
      break
    }
  }
}
