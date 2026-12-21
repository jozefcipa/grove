import Foundation

extension Git {
  /// Finds the repo containing `path`: its common git dir (identity) and the worktree root, if any.
  static func locate(_ path: String) async throws -> (commonDir: String, topLevel: String?) {
    let common = try await text(["rev-parse", "--path-format=absolute", "--git-common-dir"], in: path)
    let top = try? await text(["rev-parse", "--show-toplevel"], in: path)
    return (common, top)
  }

  static func status(in worktree: String) async -> WorktreeStatus {
    let data = try? await run(["status", "--porcelain=v2", "-z", "--untracked-files=all"], in: worktree)
    return data.map(StatusParser.parse) ?? WorktreeStatus()
  }

  /// Reads worktrees (with their status) and branches of one repo. Never throws: a broken repo
  /// becomes a placeholder carrying the error so it stays visible in the sidebar.
  static func snapshot(commonDir: String) async -> RepoSnapshot {
    do {
      async let list = text(["worktree", "list", "--porcelain"], in: commonDir)
      async let refs = run(
        ["for-each-ref", "--sort=refname", "--format=%(refname)%00%(worktreepath)", "refs/heads", "refs/remotes"],
        in: commonDir)
      // Prunable = directory already gone; those are "removed" workspaces.
      let entries = WorktreeListParser.parse(try await list).filter { !$0.isPrunable }
      let branches = BranchParser.parse(try await refs)

      var worktrees: [Worktree] = []
      await withTaskGroup(of: (Int, Worktree).self) { group in
        for (index, entry) in entries.enumerated() where !entry.isBare {
          group.addTask {
            let worktree = Worktree(
              path: entry.path, head: entry.head,
              branch: entry.branchRef?.dropPrefix("refs/heads/"),
              isMain: index == 0, status: await status(in: entry.path))
            return (index, worktree)
          }
        }
        var indexed: [(Int, Worktree)] = []
        for await result in group { indexed.append(result) }
        worktrees = indexed.sorted { $0.0 < $1.0 }.map(\.1)
      }
      return RepoSnapshot(
        id: commonDir, name: RepoSnapshot.displayName(commonDir: commonDir),
        worktrees: worktrees, branches: branches)
    } catch {
      return .placeholder(id: commonDir, error: "\(error)")
    }
  }
}
