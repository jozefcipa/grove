import Foundation

/// Node of the sidebar tree: three folders — Workspaces, Branches, Remotes — with their rows.
final class SidebarItem {
  enum Kind {
    case folder(count: Int)
    case worktree(Worktree)
    case branch(Branch)
    case message
  }

  let id: String
  let kind: Kind
  let title: String
  let selection: Selection?
  /// Folders only: whether it starts expanded before the user has toggled it.
  let defaultOpen: Bool
  var children: [SidebarItem] = []

  init(id: String, kind: Kind, title: String, selection: Selection? = nil, defaultOpen: Bool = false) {
    self.id = id
    self.kind = kind
    self.title = title
    self.selection = selection
    self.defaultOpen = defaultOpen
  }

  var isFolder: Bool { if case .folder = kind { return true }; return false }
  var isExpandable: Bool { !children.isEmpty }

  static func tree(for repo: RepoSnapshot) -> [SidebarItem] {
    var roots: [SidebarItem] = []

    let workspaces = SidebarItem(
      id: "\(repo.id)|Workspaces", kind: .folder(count: repo.worktrees.count), title: "Workspaces", defaultOpen: true)
    workspaces.children = repo.worktrees.map {
      SidebarItem(id: "\(repo.id)|w|\($0.path)", kind: .worktree($0), title: $0.title, selection: .worktree(path: $0.path))
    }
    if let error = repo.error {
      workspaces.children.append(SidebarItem(id: "\(repo.id)|error", kind: .message, title: error))
    }
    roots.append(workspaces)

    for (name, remote) in [("Branches", false), ("Remotes", true)] {
      let branches = repo.branches.filter { $0.isRemote == remote }
      guard !branches.isEmpty else { continue }
      let folder = SidebarItem(id: "\(repo.id)|\(name)", kind: .folder(count: branches.count), title: name)
      folder.children = branches.map {
        SidebarItem(id: "\(repo.id)|b|\($0.ref)", kind: .branch($0), title: $0.name, selection: .branch(ref: $0.ref))
      }
      roots.append(folder)
    }
    return roots
  }
}
