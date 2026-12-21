import Foundation

extension Git {
  /// URL of `origin` (or the first remote when there is no origin); nil for repos without remotes.
  static func remoteURL(commonDir: String) async -> String? {
    guard let listing = try? await text(["remote"], in: commonDir) else { return nil }
    let names = listing.split(whereSeparator: \.isNewline).map(String.init)
    guard let name = names.contains("origin") ? "origin" : names.first else { return nil }
    return try? await text(["remote", "get-url", name], in: commonDir)
  }
}
