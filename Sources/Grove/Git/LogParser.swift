import Foundation

/// Parses `git log --format=%H %x00 %P %x00 %an %x00 %at %x00 %D %x00 %s %x1e`.
enum LogParser {
  static let format = "--format=%H%x00%P%x00%an%x00%at%x00%D%x00%s%x1e"

  static func parse(_ data: Data) -> [Commit] {
    String(decoding: data, as: UTF8.self).split(separator: "\u{1e}").compactMap { record in
      let f = record.split(separator: "\0", maxSplits: 5, omittingEmptySubsequences: false)
      guard f.count == 6 else { return nil }
      let refs = f[4].split(separator: ",").compactMap { raw -> String? in
        let ref = raw.trimmingCharacters(in: .whitespaces)
        if ref.hasPrefix("tag: ") { return nil }
        return ref.dropPrefix("HEAD -> ") ?? ref
      }
      return Commit(
        sha: f[0].trimmingCharacters(in: .whitespacesAndNewlines),
        parents: f[1].split(separator: " ").map(String.init),
        author: String(f[2]),
        date: Date(timeIntervalSince1970: TimeInterval(f[3]) ?? 0),
        refs: refs,
        subject: String(f[5]))
    }
  }
}
