import Foundation

struct DiffLine: Equatable {
  enum Kind { case context, added, removed, meta }
  let kind: Kind
  let text: String
  let oldNumber: Int?
  let newNumber: Int?
}

struct Hunk: Equatable {
  /// The `@@ -a,b +c,d @@ section` line.
  let header: String
  let lines: [DiffLine]
  /// Exact patch text of this hunk (header line included), ready for `git apply`.
  let raw: String
}

struct FileDiff: Equatable {
  /// Patch preamble (`diff --git` … `+++`), needed to turn one hunk into an applicable patch.
  var header = ""
  var hunks: [Hunk] = []
  /// Preamble lines worth showing when there are no hunks (mode change, binary, rename…).
  var notes: [String] = []
  /// Longest line in UTF-8 bytes, used to size the horizontal scroll area.
  var longestLine = 0
}
