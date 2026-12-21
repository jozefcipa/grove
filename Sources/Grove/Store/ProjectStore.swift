import Foundation

/// Persisted app state: the 10 most recently opened directories and the repos that had a window open.
enum ProjectStore {
  static let recentLimit = 10
  private static let defaults = UserDefaults.standard

  /// Most recent first; directories that no longer exist are skipped.
  static var recent: [String] {
    (defaults.stringArray(forKey: "recent") ?? []).filter { FileManager.default.fileExists(atPath: $0) }
  }

  static func noteRecent(_ path: String) {
    var list = defaults.stringArray(forKey: "recent") ?? []
    list.removeAll { $0 == path }
    list.insert(path, at: 0)
    defaults.set(Array(list.prefix(recentLimit)), forKey: "recent")
  }

  static func removeRecent(_ path: String) {
    var list = defaults.stringArray(forKey: "recent") ?? []
    list.removeAll { $0 == path }
    defaults.set(list, forKey: "recent")
  }

  static func clearRecent() { defaults.removeObject(forKey: "recent") }

  /// Repo ids (common git dirs) with an open window — reopened on the next launch.
  static var open: [String] {
    get { defaults.stringArray(forKey: "openRepos") ?? [] }
    set { defaults.set(newValue, forKey: "openRepos") }
  }
}
