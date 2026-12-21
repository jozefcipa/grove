import AppKit

/// File → Settings…: a toolbar-style tab window (Appearance, Links). New tabs are one more child controller.
@MainActor
final class SettingsWindowController {
  private var window: NSWindow?

  func show() {
    if window == nil { window = makeWindow() }
    window?.makeKeyAndOrderFront(nil)
    NSApp.activate()
  }

  private func makeWindow() -> NSWindow {
    let tabs = TitledTabViewController()
    tabs.title = "Appearance"
    tabs.tabStyle = .toolbar
    for (controller, label, symbol) in [
      (AppearanceSettingsViewController() as NSViewController, "Appearance", "paintpalette"),
      (LinksSettingsViewController() as NSViewController, "Git Links", "link"),
    ] {
      let item = NSTabViewItem(viewController: controller)
      item.label = label
      item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
      tabs.addTabViewItem(item)
    }
    let window = NSWindow(contentViewController: tabs)
    window.styleMask = [.titled, .closable]
    window.isReleasedWhenClosed = false
    window.center()
    return window
  }
}

/// Toolbar-style tab controller that puts the selected tab's name in the window title.
final class TitledTabViewController: NSTabViewController {
  override func cancelOperation(_ sender: Any?) { view.window?.performClose(nil) }

  override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
    super.tabView(tabView, didSelect: tabViewItem)
    title = tabViewItem?.label ?? "Settings"  // AppKit mirrors a content controller's title into its window
  }
}
