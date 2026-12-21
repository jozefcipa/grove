import Foundation

/// Parses `for-each-ref --format=%(refname)%00%(worktreepath)` output.
enum BranchParser {
  static func parse(_ data: Data) -> [Branch] {
    String(decoding: data, as: UTF8.self)
      .split(whereSeparator: \.isNewline)
      .compactMap { line in
        let f = line.split(separator: "\0", maxSplits: 1, omittingEmptySubsequences: false)
        guard let ref = f.first.map(String.init) else { return nil }
        let worktree = f.count > 1 && !f[1].isEmpty ? String(f[1]) : nil
        if let name = ref.dropPrefix("refs/heads/") {
          return Branch(ref: ref, name: name, isRemote: false, worktreePath: worktree)
        }
        // `origin/HEAD` is a pointer, not a branch.
        if let name = ref.dropPrefix("refs/remotes/"), !name.hasSuffix("/HEAD") {
          return Branch(ref: ref, name: name, isRemote: true, worktreePath: nil)
        }
        return nil
      }
  }
}
