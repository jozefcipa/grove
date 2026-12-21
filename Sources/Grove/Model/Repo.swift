import Foundation

/// One checked-out working tree of a repo (`git worktree`).
struct Worktree: Equatable, Identifiable {
  let path: String
  let head: String
  let branch: String?
  let isMain: Bool
  var status = WorktreeStatus()

  var id: String { path }
  var folderName: String { (path as NSString).lastPathComponent }
  var title: String { branch ?? "detached · \(head.prefix(7))" }
  var changeCount: Int { Set((status.staged + status.unstaged).map(\.path)).count }
}

struct Branch: Equatable, Identifiable {
  let ref: String
  let name: String
  let isRemote: Bool
  /// Path of the worktree that has this branch checked out, if any.
  let worktreePath: String?

  var id: String { ref }
}

/// Everything the UI shows about one repo. `id` is the repo's common git dir, which is the same
/// from every worktree and survives the main worktree being moved around.
struct RepoSnapshot: Equatable, Identifiable {
  let id: String
  var name: String
  var worktrees: [Worktree] = []
  var branches: [Branch] = []
  var error: String?

  static func placeholder(id: String, error: String? = nil) -> RepoSnapshot {
    RepoSnapshot(id: id, name: displayName(commonDir: id), error: error)
  }

  static func displayName(commonDir: String) -> String {
    let url = URL(fileURLWithPath: commonDir)
    let last = url.lastPathComponent
    if last == ".git" || last == ".bare" { return url.deletingLastPathComponent().lastPathComponent }
    return last.hasSuffix(".git") ? String(last.dropLast(4)) : last
  }
}
