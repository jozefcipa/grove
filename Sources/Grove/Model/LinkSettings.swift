import Foundation

/// Text in a commit subject that becomes a link: a regex and the URL it opens.
struct LinkRule: Codable, Equatable {
  /// Regex run on the commit subject; capture groups become `{1}`, `{2}`…
  var pattern: String
  /// URL template. Besides `{1}`… it may use `{owner}`, `{repo}`, `{org}`, `{project}` from the origin URL.
  /// A rule whose placeholder can't be filled (e.g. `{owner}` on an Azure DevOps repo) is skipped.
  var url: String
}

/// The user-editable list of link rules. Rules are tried in order; the first that resolves wins.
struct LinkSettings: Codable, Equatable {
  var rules: [LinkRule]

  static let defaults = LinkSettings(rules: [
    // On GitHub-hosted repos {org} is unknown: replace it with your Azure DevOps organisation.
    LinkRule(pattern: #"AB#(\d+)"#, url: "https://dev.azure.com/{org}/_workitems/edit/{1}"),
    LinkRule(pattern: #"(?<![\w/&])#(\d+)"#, url: "https://github.com/{owner}/{repo}/pull/{1}"),
    LinkRule(pattern: #"(?<![\w/&])#(\d+)"#, url: "https://dev.azure.com/{org}/{project}/_git/{repo}/pullrequest/{1}"),
  ])

  // MARK: persistence

  static let didChange = Notification.Name("LinkSettings.didChange")
  private static let key = "linkRules"

  static var current: LinkSettings {
    get {
      guard let data = UserDefaults.standard.data(forKey: key),
        let stored = try? JSONDecoder().decode(LinkSettings.self, from: data)
      else { return .defaults }
      return stored
    }
    set {
      UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: key)
      NotificationCenter.default.post(name: didChange, object: nil)
    }
  }
}
