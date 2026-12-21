import AppKit

/// Table row that draws its selection in the scheme's selection colour instead of the system accent.
final class ThemedRowView: NSTableRowView {
  var horizontalInset: CGFloat = 10

  override func drawSelection(in dirtyRect: NSRect) {
    guard selectionHighlightStyle != .none else { return }
    (isEmphasized ? Theme.selection : NSColor.unemphasizedSelectedContentBackgroundColor).setFill()
    NSBezierPath(roundedRect: bounds.insetBy(dx: horizontalInset, dy: 1), xRadius: 6, yRadius: 6).fill()
  }
}
