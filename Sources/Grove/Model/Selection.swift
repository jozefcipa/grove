import Foundation

/// What the sidebar of one repo window has selected.
enum Selection: Equatable {
  case worktree(path: String)
  case branch(ref: String)
}
