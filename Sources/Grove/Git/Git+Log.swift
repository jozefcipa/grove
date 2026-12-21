import Foundation

extension Git {
  private static let emptyTree = "4b825dc642cb6eb9a060e54bf8d69288fbee4904"
  // ponytail: newest 500 commits only, no paging or graph lanes — add when a longer history is needed.
  private static let logLimit = "500"

  static func log(ref: String, in dir: String) async throws -> [Commit] {
    LogParser.parse(try await run(["log", "-n", logLimit, "--no-color", LogParser.format, ref, "--"], in: dir))
  }

  /// Files touched by a commit (against its first parent, so merges show what they brought in).
  static func files(of commit: Commit, in dir: String) async throws -> [FileChange] {
    let base = commit.parents.first ?? emptyTree
    return NameStatusParser.parse(
      try await run(["diff", "--name-status", "-z", "--no-color", base, commit.sha], in: dir))
  }

  static func diff(of change: FileChange, in commit: Commit, dir: String) async throws -> FileDiff {
    let base = commit.parents.first ?? emptyTree
    let args = ["diff", "--no-ext-diff", "--no-color", base, commit.sha, "--"] + change.paths
    return DiffParser.parse(try await run(args, in: dir))
  }
}
