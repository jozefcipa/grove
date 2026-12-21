import Foundation

/// A row of the history list: the uncommitted "New changes" on top, then commits, newest first.
enum HistoryRow: Equatable {
  case newChanges(fileCount: Int)
  case commit(Commit)

  /// Stable across reloads, so the selection survives rows appearing above it.
  var key: String {
    switch self {
    case .newChanges: return "new-changes"
    case .commit(let commit): return commit.sha
    }
  }
}

/// Where a history view reads from: a ref, run from a directory that can resolve it.
struct HistorySource: Equatable {
  let ref: String
  let dir: String
}
