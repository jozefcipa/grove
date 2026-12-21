import AppKit

enum Alerts {
  @MainActor
  static func show(_ error: Error, title: String = "Git command failed") {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = "\(error)"
    alert.alertStyle = .warning
    alert.runModal()
  }
}
