import Foundation

struct LinkMatch: Equatable {
  /// UTF-16 range inside the text that was scanned.
  let range: NSRange
  let url: URL
}

/// Finds links in commit subjects and builds commit URLs for one repo, from its origin URL and the settings.
final class LinkResolver {
  /// Origin URL patterns; every named group becomes a template variable.
  private static let remotePatterns = [
    #"github\.com[^:/]*[:/](?<owner>[^/]+)/(?<repo>[^/]+?)(?:\.git)?/?$"#,
    #"dev\.azure\.com/(?<org>[^/]+)/(?<project>[^/]+)/_git/(?<repo>[^/?]+)"#,
    #"ssh\.dev\.azure\.com:v3/(?<org>[^/]+)/(?<project>[^/]+)/(?<repo>[^/]+)"#,
    #"(?<org>[^./@]+)\.visualstudio\.com/(?:DefaultCollection/)?(?<project>[^/]+)/_git/(?<repo>[^/?]+)"#,
  ]

  private let variables: [String: String]
  private let rules: [(regex: NSRegularExpression, url: String)]
  private var cache: [String: [LinkMatch]] = [:]

  init(remoteURL: String?, settings: LinkSettings) {
    let remote = remoteURL ?? ""
    var found: [String: String] = [:]
    for pattern in Self.remotePatterns {
      Self.captureNamedGroups(pattern, in: remote, into: &found)
    }
    variables = found
    rules = settings.rules.compactMap { rule in
      guard let regex = try? NSRegularExpression(pattern: rule.pattern), !rule.pattern.isEmpty else { return nil }
      return (regex, rule.url)
    }
  }

  /// Links in `text`; where rules overlap, the earlier rule wins.
  func links(in text: String) -> [LinkMatch] {
    if let cached = cache[text] { return cached }
    var result: [LinkMatch] = []
    let whole = NSRange(text.startIndex..., in: text)
    for (regex, template) in rules {
      for match in regex.matches(in: text, range: whole) {
        guard !result.contains(where: { NSIntersectionRange($0.range, match.range).length > 0 }) else { continue }
        let captures = (0..<match.numberOfRanges).map { index -> String in
          Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
        }
        if let url = Self.expand(template, captures: captures, variables: variables).flatMap(URL.init(string:)) {
          result.append(LinkMatch(range: match.range, url: url))
        }
      }
    }
    result.sort { $0.range.location < $1.range.location }
    cache[text] = result
    return result
  }

  /// Where the commit lives on GitHub / Azure DevOps (the "open" icon); nil for other hosts.
  func commitURL(sha: String) -> URL? {
    let templates = [
      "https://github.com/{owner}/{repo}/commit/{sha}",
      "https://dev.azure.com/{org}/{project}/_git/{repo}/commit/{sha}",
    ]
    let all = variables.merging(["sha": sha]) { $1 }
    return templates.lazy.compactMap { Self.expand($0, captures: [], variables: all) }.compactMap(URL.init(string:)).first
  }

  // MARK: helpers

  /// Runs `pattern` on `text` and stores every named group that took part in the match.
  private static func captureNamedGroups(_ pattern: String, in text: String, into found: inout [String: String]) {
    guard let regex = try? NSRegularExpression(pattern: pattern),
      let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
      let names = try? NSRegularExpression(pattern: #"\(\?<([A-Za-z_]\w*)>"#)
    else { return }
    for name in names.matches(in: pattern, range: NSRange(pattern.startIndex..., in: pattern)) {
      guard let nameRange = Range(name.range(at: 1), in: pattern) else { continue }
      let key = String(pattern[nameRange])
      if let range = Range(match.range(withName: key), in: text) { found[key] = String(text[range]) }
    }
  }

  /// Fills `{1}` (capture group), `{name}` (variable) and `{a|b}` (first non-empty).
  /// Returns nil when a placeholder can't be resolved, so the text simply isn't linked.
  static func expand(_ template: String, captures: [String], variables: [String: String]) -> String? {
    guard let placeholder = try? NSRegularExpression(pattern: #"\{([^}]+)\}"#) else { return nil }
    var output = template
    for match in placeholder.matches(in: template, range: NSRange(template.startIndex..., in: template)).reversed() {
      let inner = (template as NSString).substring(with: match.range(at: 1))
      let value = inner.split(separator: "|").lazy.compactMap { key -> String? in
        let name = String(key).trimmingCharacters(in: .whitespaces)
        let found = Int(name).flatMap { captures.indices.contains($0) ? captures[$0] : nil } ?? variables[name]
        return found?.isEmpty == false ? found : nil
      }.first
      guard let value else { return nil }
      output = (output as NSString).replacingCharacters(in: match.range, with: value)
    }
    return output
  }
}
