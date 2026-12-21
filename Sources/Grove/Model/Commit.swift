import Foundation

struct Commit: Equatable, Identifiable {
  let sha: String
  let parents: [String]
  let author: String
  let date: Date
  /// Branch names pointing at this commit (tags are intentionally left out).
  let refs: [String]
  let subject: String

  var id: String { sha }
  var shortSHA: String { String(sha.prefix(7)) }
}
