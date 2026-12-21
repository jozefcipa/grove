import Foundation

extension Git {
  /// Diff of one entry of the status lists: index vs HEAD when staged, worktree vs index otherwise.
  static func diff(of change: FileChange, in worktree: String) async throws -> FileDiff {
    let args: [String]
    if change.staged {
      args = ["diff", "--no-ext-diff", "--no-color", "--cached", "--"] + change.paths
    } else if change.kind == .untracked {
      args = ["diff", "--no-ext-diff", "--no-color", "--no-index", "--", "/dev/null", change.path]
    } else {
      args = ["diff", "--no-ext-diff", "--no-color", "--"] + change.paths
    }
    // `--no-index` exits 1 when the files differ, which is the whole point here.
    return DiffParser.parse(try await run(args, in: worktree, okCodes: [0, 1]))
  }
}
