import Foundation

enum ChangeKind: String {
  case modified = "M", added = "A", deleted = "D", renamed = "R", copied = "C"
  case typeChanged = "T", untracked = "?", conflicted = "U"

  init(code: Character) { self = ChangeKind(rawValue: String(code)) ?? .modified }
}

struct FileChange: Equatable, Identifiable {
  let path: String
  let oldPath: String?
  let kind: ChangeKind
  /// True for entries of the index (staged list), false for working-tree entries.
  let staged: Bool

  var id: String { (staged ? "S:" : "U:") + path }
  /// Both sides of a rename, so staging/unstaging moves the whole rename.
  var paths: [String] { oldPath.map { [$0, path] } ?? [path] }
}

struct WorktreeStatus: Equatable {
  var staged: [FileChange] = []
  var unstaged: [FileChange] = []
}
