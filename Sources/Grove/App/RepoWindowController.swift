import AppKit

/// One window per repo: sidebar on the left, history + details on the right.
final class RepoWindowController: NSWindowController, NSWindowDelegate {
  let model: RepoModel
  var onClose: ((String) -> Void)?
  private static var cascadePoint = NSPoint.zero

  init(model: RepoModel) {
    self.model = model
    let split = NSSplitViewController()
    let sidebar = NSSplitViewItem(sidebarWithViewController: SidebarViewController(model: model))
    sidebar.minimumThickness = 220
    sidebar.maximumThickness = 420
    split.addSplitViewItem(sidebar)
    split.addSplitViewItem(NSSplitViewItem(viewController: HistoryViewController(model: model)))
    split.splitView.autosaveName = "root.split"

    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 1280, height: 800),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    window.contentViewController = split
    window.setContentSize(NSSize(width: 1280, height: 800))
    window.minSize = NSSize(width: 800, height: 480)
    window.isReleasedWhenClosed = false
    window.tabbingMode = .disallowed
    super.init(window: window)
    window.delegate = self

    let name = "repo:" + model.repoID
    if !window.setFrameUsingName(name) {
      window.center()
      Self.cascadePoint = window.cascadeTopLeft(from: Self.cascadePoint)
    }
    window.setFrameAutosaveName(name)

    model.observe { [weak self] _ in self?.syncTitle() }
    syncTitle()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  private func syncTitle() {
    window?.title = model.snapshot.name
    switch model.selection {
    case .worktree(let path)?: window?.subtitle = (path as NSString).abbreviatingWithTildeInPath
    case .branch(let ref)?:
      window?.subtitle = ref.replacingOccurrences(of: "refs/heads/", with: "")
        .replacingOccurrences(of: "refs/remotes/", with: "")
    case nil: window?.subtitle = ""
    }
  }

  // MARK: NSWindowDelegate

  /// Focusing a window re-reads its repo.
  func windowDidBecomeKey(_ notification: Notification) {
    Task { await model.refresh() }
  }

  func windowWillClose(_ notification: Notification) {
    onClose?(model.repoID)
  }
}
