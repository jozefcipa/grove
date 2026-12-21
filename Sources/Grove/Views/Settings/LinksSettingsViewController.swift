import AppKit

/// Settings → Git Links: one list of "regex → URL" rules.
final class LinksSettingsViewController: NSViewController {
  private var settings = LinkSettings.current
  private let rules = ListEditorView(
    title: "Link rules",
    hint: "A regex matched in commit messages and the URL it opens. {1}, {2}… are its capture groups; "
      + "{owner} {repo} {org} {project} come from the origin URL. First rule that resolves wins.",
    columns: [.init(title: "Pattern", width: 280, isRegex: true), .init(title: "URL", width: 420)],
    tableHeight: 300)

  override func loadView() {
    let reset = NSButton(title: "Reset to Defaults", target: self, action: #selector(resetToDefaults))
    let stack = NSStackView(views: [rules, reset])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 12
    stack.translatesAutoresizingMaskIntoConstraints = false
    rules.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

    // A plain self-sizing stack, like the Appearance tab (a scroll view's fitting width collapses the tab window).
    let root = NSView()
    root.addSubview(stack)
    NSLayoutConstraint.activate([
      root.widthAnchor.constraint(equalToConstant: 760),
      stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 20),
      stack.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -20),
      stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
      stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),
    ])
    view = root

    rules.onChange = { [weak self] rows in
      self?.settings.rules = rows.map { LinkRule(pattern: $0[0], url: $0[1]) }
      LinkSettings.current = self?.settings ?? .defaults
    }
    reloadRows()
  }

  private func reloadRows() { rules.setRows(settings.rules.map { [$0.pattern, $0.url] }) }

  @objc private func resetToDefaults() {
    settings = .defaults
    LinkSettings.current = settings
    reloadRows()
  }
}
