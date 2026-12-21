import Foundation

/// Parses `git worktree list --porcelain`.
enum WorktreeListParser {
  struct Entry: Equatable {
    var path = ""
    var head = ""
    var branchRef: String?
    var isBare = false
    var isPrunable = false
  }

  static func parse(_ text: String) -> [Entry] {
    var entries: [Entry] = []
    var current: Entry?
    func flush() {
      if let entry = current { entries.append(entry) }
      current = nil
    }
    for line in text.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline) {
      if let path = line.dropPrefix("worktree ") {
        flush()
        current = Entry(path: path)
      } else if let head = line.dropPrefix("HEAD ") {
        current?.head = head
      } else if let ref = line.dropPrefix("branch ") {
        current?.branchRef = ref
      } else if line == "bare" {
        current?.isBare = true
      } else if line.hasPrefix("prunable") {
        current?.isPrunable = true
      }
    }
    flush()
    return entries
  }
}

extension StringProtocol {
  /// The remainder after `prefix`, or nil when the string doesn't start with it.
  func dropPrefix(_ prefix: String) -> String? {
    hasPrefix(prefix) ? String(dropFirst(prefix.count)) : nil
  }
}
