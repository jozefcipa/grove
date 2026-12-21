import Foundation

/// Parses `git diff --name-status -z` (the file list of a commit).
enum NameStatusParser {
  static func parse(_ data: Data) -> [FileChange] {
    let parts = data.split(separator: 0, omittingEmptySubsequences: true)
      .map { String(decoding: $0, as: UTF8.self) }
    var changes: [FileChange] = []
    var i = 0
    while i < parts.count {
      let code = parts[i].first ?? "M"
      i += 1
      let hasOldPath = code == "R" || code == "C"
      guard i + (hasOldPath ? 1 : 0) < parts.count else { break }
      let old = hasOldPath ? parts[i] : nil
      if hasOldPath { i += 1 }
      changes.append(FileChange(path: parts[i], oldPath: old, kind: ChangeKind(code: code), staged: false))
      i += 1
    }
    return changes
  }
}
