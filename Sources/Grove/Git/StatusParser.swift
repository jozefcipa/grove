import Foundation

/// Parses `git status --porcelain=v2 -z`.
enum StatusParser {
  static func parse(_ data: Data) -> WorktreeStatus {
    var status = WorktreeStatus()
    let records = data.split(separator: 0, omittingEmptySubsequences: true)
      .map { String(decoding: $0, as: UTF8.self) }
    var i = 0
    while i < records.count {
      let record = records[i]
      i += 1
      switch record.first {
      case "1":  // 1 XY sub mH mI mW hH hI path
        let f = record.split(separator: " ", maxSplits: 8, omittingEmptySubsequences: false)
        if f.count == 9 { add(xy: f[1], path: String(f[8]), oldPath: nil, to: &status) }
      case "2":  // 2 XY sub mH mI mW hH hI Xscore path, then the original path as its own record
        let f = record.split(separator: " ", maxSplits: 9, omittingEmptySubsequences: false)
        let old = i < records.count ? records[i] : nil
        i += 1
        if f.count == 10 { add(xy: f[1], path: String(f[9]), oldPath: old, to: &status) }
      case "u":  // u XY sub m1 m2 m3 mW h1 h2 h3 path
        let f = record.split(separator: " ", maxSplits: 10, omittingEmptySubsequences: false)
        if f.count == 11 {
          status.unstaged.append(
            FileChange(path: String(f[10]), oldPath: nil, kind: .conflicted, staged: false))
        }
      case "?":
        status.unstaged.append(
          FileChange(path: String(record.dropFirst(2)), oldPath: nil, kind: .untracked, staged: false))
      default:  // `#` headers and `!` ignored entries
        break
      }
    }
    return status
  }

  private static func add(xy: Substring, path: String, oldPath: String?, to status: inout WorktreeStatus) {
    guard let x = xy.first, let y = xy.last else { return }
    if x != "." {
      status.staged.append(FileChange(path: path, oldPath: oldPath, kind: ChangeKind(code: x), staged: true))
    }
    if y != "." {
      status.unstaged.append(FileChange(path: path, oldPath: nil, kind: ChangeKind(code: y), staged: false))
    }
  }
}
