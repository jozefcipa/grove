import AppKit

/// The index mutations behind the buttons and the space key (New changes only).
extension DetailViewController {
  func toggle(_ change: FileChange) {
    perform { path in
      if change.staged {
        try await Git.unstage(change.paths, in: path)
      } else {
        try await Git.stage(change.paths, in: path)
      }
    }
  }

  func sectionAction(_ index: Int) {
    let staged = sections.filter { !$0.files.isEmpty }[index].files.first?.staged ?? false
    perform { path in
      if staged { try await Git.unstageAll(in: path) } else { try await Git.stageAll(in: path) }
    }
  }

  func applyHunk(_ index: Int) {
    guard let change = current, let shown = currentDiff else { return }
    perform { path in
      try await Git.applyHunk(index, of: shown, reverse: change.staged, in: path)
    }
  }

  /// Runs an index mutation, then re-reads the repo right away instead of waiting for the next sync.
  private func perform(_ action: @escaping (String) async throws -> Void) {
    guard case .workingTree(let path) = content else { return }
    Task { @MainActor in
      do {
        try await action(path)
      } catch {
        Alerts.show(error)
      }
      await model.refresh()
    }
  }
}
