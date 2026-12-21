import AppKit

/// Styled commit subject: coloured conventional-commit prefix and clickable links.
enum CommitSubject {
  private static let prefix = try! NSRegularExpression(pattern: #"^([A-Za-z]+)(\([^)]*\))?(!)?:"#)

  static func attributed(
    _ subject: String, links: [LinkMatch], hoveredLink: Int?, selected: Bool, font: NSFont
  ) -> NSAttributedString {
    let style = NSMutableParagraphStyle()
    style.lineBreakMode = .byTruncatingTail
    let base: NSColor = selected ? .alternateSelectedControlTextColor : .labelColor
    let text = NSMutableAttributedString(
      string: subject, attributes: [.font: font, .foregroundColor: base, .paragraphStyle: style])

    let whole = NSRange(subject.startIndex..., in: subject)
    if let match = prefix.firstMatch(in: subject, range: whole) {
      let type = (subject as NSString).substring(with: match.range(at: 1))
      let bold = NSFont.systemFont(ofSize: font.pointSize, weight: .semibold)
      text.addAttribute(.font, value: bold, range: match.range)
      if !selected, let color = Theme.commitTypeColor(type) {
        text.addAttribute(.foregroundColor, value: color, range: match.range(at: 1))
      }
      if !selected, match.range(at: 2).location != NSNotFound {  // the (scope)
        text.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: match.range(at: 2))
      }
    }

    for (index, link) in links.enumerated() {
      text.addAttribute(.foregroundColor, value: selected ? NSColor.alternateSelectedControlTextColor : Theme.link, range: link.range)
      if index == hoveredLink {
        text.addAttributes(
          [.underlineStyle: NSUnderlineStyle.single.rawValue, .underlineColor: selected ? NSColor.alternateSelectedControlTextColor : Theme.link],
          range: link.range)
      }
    }
    return text
  }

  /// Horizontal extent of each link when the subject is drawn from x = 0 (hit testing).
  static func linkExtents(in text: NSAttributedString, links: [LinkMatch]) -> [ClosedRange<CGFloat>] {
    links.map { link in
      let start = text.attributedSubstring(from: NSRange(location: 0, length: link.range.location)).size().width
      let end = text.attributedSubstring(from: NSRange(location: 0, length: NSMaxRange(link.range))).size().width
      return start...end
    }
  }
}
