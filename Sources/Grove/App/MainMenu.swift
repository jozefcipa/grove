import AppKit

enum MainMenu {
  static func build(recentMenu: NSMenu) -> NSMenu {
    let main = NSMenu()
    @discardableResult
    func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenu {
      let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
      let menu = NSMenu(title: title)
      items.forEach(menu.addItem)
      item.submenu = menu
      main.addItem(item)
      return menu
    }
    func item(_ title: String, _ action: Selector?, _ key: String = "", _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
      let entry = NSMenuItem(title: title, action: action, keyEquivalent: key)
      entry.keyEquivalentModifierMask = mods
      return entry
    }
    func arrow(_ key: Int) -> String { String(UnicodeScalar(key)!) }

    let recent = NSMenuItem(title: "Open Recent", action: nil, keyEquivalent: "")
    recent.submenu = recentMenu

    submenu("Grove", [
      item("About Grove", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
      .separator(),
      item("Hide Grove", #selector(NSApplication.hide(_:)), "h"),
      item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
      .separator(),
      item("Quit Grove", #selector(NSApplication.terminate(_:)), "q"),
    ])
    submenu("File", [
      item("Add Repository…", #selector(AppDelegate.showWizard(_:)), "n"),
      recent,
      .separator(),
      item("Settings…", #selector(AppDelegate.openSettings(_:)), ","),
      .separator(),
      item("Close Window", #selector(NSWindow.performClose(_:)), "w"),
    ])
    submenu("Edit", [
      item("Copy", #selector(NSText.copy(_:)), "c"),
      item("Select All", #selector(NSText.selectAll(_:)), "a"),
    ])
    submenu("View", [
      item("Refresh", #selector(AppDelegate.refresh(_:)), "r"),
      item("Toggle Sidebar", #selector(NSSplitViewController.toggleSidebar(_:)), "s", [.command, .control]),
    ])
    NSApp.windowsMenu = submenu("Window", [
      item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
      item("Zoom", #selector(NSWindow.performZoom(_:))),
      .separator(),
      item("Next Window", #selector(AppDelegate.nextWindow(_:)), arrow(NSRightArrowFunctionKey), [.command, .control]),
      item("Previous Window", #selector(AppDelegate.previousWindow(_:)), arrow(NSLeftArrowFunctionKey), [.command, .control]),
    ])
    return main
  }
}
