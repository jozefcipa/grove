import Foundation

/// Parses the unified diff of a single file.
enum DiffParser {
  static func parse(_ data: Data) -> FileDiff {
    // Split on raw bytes: Swift treats "\r\n" as one Character, so a String split would miss CRLF lines.
    var lines = data.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
      .map { String(decoding: $0, as: UTF8.self) }
    if lines.last?.isEmpty == true { lines.removeLast() }

    var header: [String] = []
    var hunks: [Hunk] = []
    var current: HunkBuilder?
    var longest = 0
    for line in lines {
      if line.hasPrefix("@@") {
        if let done = current { hunks.append(done.build()) }
        current = HunkBuilder(header: line)
      } else if current != nil {
        current!.add(line)
        longest = max(longest, line.utf8.count)
      } else {
        header.append(line)
      }
    }
    if let done = current { hunks.append(done.build()) }

    let hidden = ["diff ", "index ", "--- ", "+++ "]
    return FileDiff(
      header: header.isEmpty ? "" : header.joined(separator: "\n") + "\n",
      hunks: hunks,
      notes: header.filter { line in !hidden.contains { line.hasPrefix($0) } },
      longestLine: longest)
  }

  /// Start line numbers from `@@ -12,5 +14,6 @@`. Tolerant of combined-diff headers (`@@@`).
  static func startNumbers(_ header: String) -> (old: Int, new: Int) {
    var old = 0, new = 0
    for token in header.split(separator: " ").prefix(4) {
      let digits = token.dropFirst().prefix { $0.isNumber }
      if token.hasPrefix("-") { old = Int(digits) ?? 0 } else if token.hasPrefix("+") { new = Int(digits) ?? 0 }
    }
    return (old, new)
  }
}

private struct HunkBuilder {
  let header: String
  var raw: [String] = []
  var lines: [DiffLine] = []
  var old: Int
  var new: Int

  init(header: String) {
    self.header = header
    (old, new) = DiffParser.startNumbers(header)
  }

  mutating func add(_ line: String) {
    raw.append(line)
    var text = String(line.dropFirst())
    if text.last == "\r" { text.removeLast() }
    switch line.first {
    case "+":
      lines.append(DiffLine(kind: .added, text: text, oldNumber: nil, newNumber: new))
      new += 1
    case "-":
      lines.append(DiffLine(kind: .removed, text: text, oldNumber: old, newNumber: nil))
      old += 1
    case "\\":  // "\ No newline at end of file"
      lines.append(DiffLine(kind: .meta, text: line, oldNumber: nil, newNumber: nil))
    default:
      lines.append(DiffLine(kind: .context, text: text, oldNumber: old, newNumber: new))
      old += 1
      new += 1
    }
  }

  func build() -> Hunk {
    Hunk(header: header, lines: lines, raw: ([header] + raw).joined(separator: "\n") + "\n")
  }
}
