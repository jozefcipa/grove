import AppKit

enum ModelEvent {
  /// The repo snapshot changed.
  case repo
  case selection
  /// A refresh pass finished (even if nothing changed) — open diffs re-read their file.
  case tick
  /// The origin URL or the link settings changed: commit rows must re-resolve their links.
  case links
}

/// State of one repo window: its snapshot, the sidebar selection, and the 30s sync.
/// (Refresh on window focus is triggered by the window controller.)
@MainActor
final class RepoModel {
  let repoID: String
  private(set) var snapshot: RepoSnapshot
  private(set) var selection: Selection?
  private(set) var links = LinkResolver(remoteURL: nil, settings: .current)
  private var remoteURL: String?
  private var settingsObserver: NSObjectProtocol?

  private var observers: [(ModelEvent) -> Void] = []
  private var generation = 0
  private var timer: Timer?
  private static let syncInterval: TimeInterval = 30

  init(repoID: String) {
    self.repoID = repoID
    snapshot = .placeholder(id: repoID)
  }

  func observe(_ handler: @escaping (ModelEvent) -> Void) { observers.append(handler) }
  private func emit(_ event: ModelEvent) { observers.forEach { $0(event) } }

  func worktree(path: String) -> Worktree? { snapshot.worktrees.first { $0.path == path } }

  // MARK: lifecycle

  /// Loads the repo and selects `path` (a workspace root) or else the first workspace.
  func start(selecting path: String? = nil) {
    timer = Timer.scheduledTimer(withTimeInterval: Self.syncInterval, repeats: true) { [weak self] _ in
      Task { @MainActor in await self?.refresh() }
    }
    settingsObserver = NotificationCenter.default.addObserver(
      forName: LinkSettings.didChange, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.rebuildLinks() }
    }
    Task {
      remoteURL = await Git.remoteURL(commonDir: repoID)
      rebuildLinks()
    }
    Task {
      await refresh()
      if let path, worktree(path: path) != nil {
        select(.worktree(path: path))
      } else if selection == nil, let first = snapshot.worktrees.first {
        select(.worktree(path: first.path))
      }
    }
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    settingsObserver.map(NotificationCenter.default.removeObserver)
    settingsObserver = nil
  }

  private func rebuildLinks() {
    links = LinkResolver(remoteURL: remoteURL, settings: .current)
    emit(.links)
  }

  // MARK: commands

  func select(_ newSelection: Selection?) {
    guard newSelection != selection else { return }
    selection = newSelection
    emit(.selection)
  }

  /// Re-reads the repo. A pass that a newer one has overtaken is dropped, so a slow timer refresh
  /// can't overwrite a fresh post-staging one.
  func refresh() async {
    generation += 1
    let mine = generation
    let fresh = await Git.snapshot(commonDir: repoID)
    guard mine == generation else { return }
    if fresh != snapshot {
      snapshot = fresh
      emit(.repo)
    }
    reconcileSelection()
    emit(.tick)
  }

  /// A removed workspace/branch must not leave a stale diff open: fall back to the first workspace.
  private func reconcileSelection() {
    let fallback = snapshot.worktrees.first.map { Selection.worktree(path: $0.path) }
    switch selection {
    case .worktree(let path)?:
      if worktree(path: path) == nil { select(fallback) }
    case .branch(let ref)?:
      if !snapshot.branches.contains(where: { $0.ref == ref }) { select(fallback) }
    case nil:
      break
    }
  }
}
