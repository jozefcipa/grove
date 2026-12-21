import AppKit

enum DiffRow {
  case note(String)
  case hunk(index: Int, header: String)
  case line(DiffLine)
}

/// One custom-drawn diff row. Rows are recycled by the table, so scrolling a 100k-line diff
/// only ever draws what is on screen.
final class DiffRowView: NSView {
  static let numberWidth: CGFloat = 44
  static let signWidth: CGFloat = 16
  static var textX: CGFloat { numberWidth * 2 + signWidth + 4 }

  private var row: DiffRow = .note("")
  private let button = NSButton()
  var onHunkAction: (() -> Void)?

  override var isFlipped: Bool { true }

  override init(frame: NSRect) {
    super.init(frame: frame)
    button.bezelStyle = .rounded
    button.controlSize = .small
    button.font = .systemFont(ofSize: 11, weight: .medium)
    button.target = self
    button.action = #selector(clicked)
    addSubview(button)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func configure(_ row: DiffRow, hunkActionTitle: String?) {
    self.row = row
    if case .hunk = row, let title = hunkActionTitle {
      button.title = title
      button.sizeToFit()
      button.isHidden = false
    } else {
      button.isHidden = true
    }
    needsLayout = true
    needsDisplay = true
  }

  @objc private func clicked() { onHunkAction?() }

  override func layout() {
    super.layout()
    button.frame.origin = NSPoint(x: 8, y: (bounds.height - button.frame.height) / 2)
  }

  // MARK: drawing

  private static let textAttributes: [NSAttributedString.Key: Any] = [
    .font: Theme.mono, .foregroundColor: NSColor.labelColor,
  ]
  private static let dimAttributes: [NSAttributedString.Key: Any] = [
    .font: Theme.mono, .foregroundColor: NSColor.tertiaryLabelColor,
  ]
  private static let hunkAttributes: [NSAttributedString.Key: Any] = [
    .font: Theme.mono, .foregroundColor: NSColor.secondaryLabelColor,
  ]

  override func draw(_ dirtyRect: NSRect) {
    switch row {
    case .note(let text):
      (text as NSString).draw(at: NSPoint(x: 12, y: 1), withAttributes: Self.hunkAttributes)
    case .hunk(_, let header):
      Theme.hunkBackground.setFill()
      bounds.fill()
      let x = button.isHidden ? 12 : button.frame.maxX + 10
      (header as NSString).draw(at: NSPoint(x: x, y: (bounds.height - 15) / 2), withAttributes: Self.hunkAttributes)
    case .line(let line):
      drawLine(line)
    }
  }

  private func drawLine(_ line: DiffLine) {
    let numbers = Self.numberWidth
    switch line.kind {
    case .added:
      Theme.addBackground.setFill()
      bounds.fill()
      Theme.addGutter.setFill()
      NSRect(x: 0, y: 0, width: numbers * 2, height: bounds.height).fill()
    case .removed:
      Theme.removeBackground.setFill()
      bounds.fill()
      Theme.removeGutter.setFill()
      NSRect(x: 0, y: 0, width: numbers * 2, height: bounds.height).fill()
    default:
      break
    }
    drawNumber(line.oldNumber, rightEdge: numbers - 6)
    drawNumber(line.newNumber, rightEdge: numbers * 2 - 6)

    let sign: String
    switch line.kind {
    case .added: sign = "+"
    case .removed: sign = "−"
    default: sign = ""
    }
    (sign as NSString).draw(at: NSPoint(x: numbers * 2 + 3, y: 1), withAttributes: Self.dimAttributes)

    let text = line.text.contains("\t") ? line.text.replacingOccurrences(of: "\t", with: "    ") : line.text
    let attributes = line.kind == .meta ? Self.dimAttributes : Self.textAttributes
    (text as NSString).draw(at: NSPoint(x: Self.textX, y: 1), withAttributes: attributes)
  }

  private func drawNumber(_ number: Int?, rightEdge: CGFloat) {
    guard let number else { return }
    let text = String(number) as NSString
    let width = CGFloat(text.length) * Theme.monoAdvance
    text.draw(at: NSPoint(x: rightEdge - width, y: 1), withAttributes: Self.dimAttributes)
  }
}
