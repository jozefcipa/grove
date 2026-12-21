import AppKit

/// Owns the windows: one per repo (keyed by its common git dir) plus the welcome wizard.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
  private var windows: [String: RepoWindowController] = [:]
  private var welcome: WelcomeWindowController?
  private let settings = SettingsWindowController()
  private let recentMenu = NSMenu(title: "Open Recent")
  /// Quitting closes every window first; those closes must not forget the open repos.
  private var terminating = false

  func applicationDidFinishLaunching(_ notification: Notification) {
    AppearanceMode.apply()
    recentMenu.delegate = self
    NSApp.mainMenu = MainMenu.build(recentMenu: recentMenu)
    Task { await restoreWindows() }
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    terminating = true
    return .terminateNow
  }

  /// The wizard takes over when the last window goes, so the app only quits from the wizard or ⌘Q.
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if !flag { showWelcome() }
    return true
  }

  /// `grove <dir>` and folders dropped on the Dock icon arrive here.
  func application(_ application: NSApplication, open urls: [URL]) {
    Task { for url in urls { await open(url.path) } }
  }

  // MARK: opening

  private func restoreWindows() async {
    for id in ProjectStore.open { await open(id, restoring: true) }
    // A `grove <dir>` launch delivers its URL right after startup; don't flash the wizard before it.
    try? await Task.sleep(for: .milliseconds(250))
    if windows.isEmpty { showWelcome() }
  }

  /// Opens `path` in its repo's window, creating the window if needed.
  func open(_ path: String, restoring: Bool = false) async {
    do {
      let (common, top) = try await Git.locate(path)
      if !restoring { ProjectStore.noteRecent(top ?? path) }

      if let existing = windows[common] {
        if let top, existing.model.worktree(path: top) != nil { existing.model.select(.worktree(path: top)) }
        existing.window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
        return
      }
      let model = RepoModel(repoID: common)
      let controller = RepoWindowController(model: model)
      controller.onClose = { [weak self] id in self?.windowClosed(id) }
      windows[common] = controller
      ProjectStore.open = ProjectStore.open.filter { $0 != common } + [common]
      controller.showWindow(nil)
      model.start(selecting: top)
      NSApp.activate()
      welcome?.close()
    } catch {
      if restoring {
        ProjectStore.open.removeAll { $0 == path }
      } else {
        Alerts.show(error, title: "Not a git repository: \((path as NSString).lastPathComponent)")
      }
    }
  }

  private func windowClosed(_ id: String) {
    guard !terminating else { return }
    guard let controller = windows.removeValue(forKey: id) else { return }
    controller.model.stop()
    ProjectStore.open.removeAll { $0 == id }
    // The window is still inside its own delegate callback; keep it alive until that returns.
    DispatchQueue.main.async { withExtendedLifetime(controller) {} }
    if windows.isEmpty { showWelcome() }
  }

  private func showWelcome() {
    if welcome == nil {
      let wizard = WelcomeWindowController()
      wizard.onBrowse = { [weak self] in self?.browseForRepository() }
      wizard.onOpen = { [weak self] path in Task { await self?.open(path) } }
      wizard.onClose = { [weak self] in
        self?.welcome = nil
        if self?.windows.isEmpty == true { NSApp.terminate(nil) }
      }
      welcome = wizard
    }
    welcome?.reload()
    welcome?.showWindow(nil)
    NSApp.activate()
  }

  // MARK: menu actions

  @objc func showWizard(_ sender: Any?) { showWelcome() }

  private func browseForRepository() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = true
    panel.prompt = "Open"
    panel.message = "Choose a git repository — all of its workspaces are added automatically."
    guard panel.runModal() == .OK else { return }
    Task { for url in panel.urls { await open(url.path) } }
  }

  @objc func refresh(_ sender: Any?) {
    guard let model = (NSApp.keyWindow?.windowController as? RepoWindowController)?.model else { return }
    Task { await model.refresh() }
  }

  @objc func openSettings(_ sender: Any?) { settings.show() }

  @objc func nextWindow(_ sender: Any?) { cycleWindows(by: 1) }
  @objc func previousWindow(_ sender: Any?) { cycleWindows(by: -1) }

  private func cycleWindows(by step: Int) {
    let candidates = NSApp.windows.filter { $0.isVisible && $0.canBecomeMain }
    guard candidates.count > 1, let index = candidates.firstIndex(where: { $0 == NSApp.keyWindow }) else { return }
    candidates[(index + step + candidates.count) % candidates.count].makeKeyAndOrderFront(nil)
  }

  // MARK: Open Recent

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    for path in ProjectStore.recent {
      let parent = (path as NSString).deletingLastPathComponent.abbreviatingHome
      menu.addItem(ClosureMenuItem(title: "\((path as NSString).lastPathComponent)  —  \(parent)") { [weak self] in
        Task { await self?.open(path) }
      })
    }
    if menu.items.isEmpty {
      let none = NSMenuItem(title: "No Recent Repositories", action: nil, keyEquivalent: "")
      none.isEnabled = false
      menu.addItem(none)
    } else {
      menu.addItem(.separator())
      menu.addItem(ClosureMenuItem(title: "Clear Menu") { ProjectStore.clearRecent() })
    }
  }
}
