import Foundation

/// The only mutating git commands in the app — and they only ever touch the index.
extension Git {
  static func stage(_ paths: [String], in worktree: String) async throws {
    try await run(["add", "-A", "--"] + paths, in: worktree)
  }

  static func unstage(_ paths: [String], in worktree: String) async throws {
    try await run(["reset", "-q", "--"] + paths, in: worktree)
  }

  static func stageAll(in worktree: String) async throws {
    try await run(["add", "-A"], in: worktree)
  }

  static func unstageAll(in worktree: String) async throws {
    try await run(["reset", "-q"], in: worktree)
  }

  /// Stages (or, with `reverse`, unstages) one hunk of `diff`.
  static func applyHunk(_ index: Int, of diff: FileDiff, reverse: Bool, in worktree: String) async throws {
    let patch = Data((diff.header + diff.hunks[index].raw).utf8)
    // --recount: trust the hunk's lines, not its (possibly stale) counts.
    var args = ["apply", "--cached", "--recount", "--whitespace=nowarn"]
    if reverse { args.append("-R") }
    try await run(args + ["-"], in: worktree, input: patch)
  }
}
