import AppKit

/// The "open project" wizard: shown at launch without repos and whenever the last repo window closes.
final class WelcomeWindowController: NSWindowController, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate {
  var onBrowse: (() -> Void)?
  var onOpen: ((String) -> Void)?
  var onClose: (() -> Void)?

  private let table = NSTableView()
  private let openButton = NSButton()
  private let empty = NSTextField(labelWithString: "No recent repositories")
  private var recents: [String] = []

  init() {
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
      styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
    window.titlebarAppearsTransparent = true
    window.titleVisibility = .hidden
    window.isReleasedWhenClosed = false
    window.isMovableByWindowBackground = true
    super.init(window: window)
    window.delegate = self
    window.contentView = buildContent()
    window.center()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func reload() {
    recents = ProjectStore.recent
    table.reloadData()
    empty.isHidden = !recents.isEmpty
  }

  private func applyTheme() { openButton.bezelColor = Theme.selection }

  func windowWillClose(_ notification: Notification) { onClose?() }

  // MARK: layout

  private func buildContent() -> NSView {
    let icon = NSImageView(image: NSApp.applicationIconImage)
    let title = NSTextField(labelWithString: "Grove")
    title.font = .systemFont(ofSize: 30, weight: .semibold)
    let subtitle = NSTextField(labelWithString: "Git workspaces at a glance")
    subtitle.font = .systemFont(ofSize: 13)
    subtitle.textColor = .secondaryLabelColor
    let open = openButton
    open.title = "Open Repository…"
    open.target = self
    open.action = #selector(browse)
    open.bezelStyle = .rounded
    open.controlSize = .large
    open.keyEquivalent = "\r"
    applyTheme()
    NotificationCenter.default.addObserver(forName: Theme.didChange, object: nil, queue: .main) { [weak self] _ in
      self?.applyTheme()
    }

    let left = NSStackView(views: [icon, title, subtitle, open])
    left.orientation = .vertical
    left.spacing = 8
    left.setCustomSpacing(20, after: subtitle)
    icon.widthAnchor.constraint(equalToConstant: 112).isActive = true
    icon.heightAnchor.constraint(equalToConstant: 112).isActive = true

    let sidebar = NSVisualEffectView()
    sidebar.material = .sidebar
    sidebar.blendingMode = .behindWindow
    sidebar.addSubview(left)
    left.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      left.centerXAnchor.constraint(equalTo: sidebar.centerXAnchor),
      left.centerYAnchor.constraint(equalTo: sidebar.centerYAnchor),
    ])

    let heading = NSTextField(labelWithString: "RECENT")
    heading.font = .systemFont(ofSize: 11, weight: .semibold)
    heading.textColor = .secondaryLabelColor
    let column = NSTableColumn(identifier: .init("recent"))
    table.addTableColumn(column)
    table.headerView = nil
    table.rowHeight = 44
    table.style = .inset
    table.selectionHighlightStyle = .none
    table.backgroundColor = .clear
    table.dataSource = self
    table.delegate = self
    table.target = self
    table.action = #selector(rowClicked)
    let scroll = NSScrollView()
    scroll.documentView = table
    scroll.drawsBackground = false
    scroll.hasVerticalScroller = true
    scroll.contentView.postsBoundsChangedNotifications = true
    NotificationCenter.default.addObserver(
      forName: NSView.boundsDidChangeNotification, object: scroll.contentView, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        self?.table.enumerateAvailableRowViews { rowView, _ in
          (rowView.view(atColumn: 0) as? RecentCellView)?.refreshHover()
        }
      }
    }
    empty.textColor = .tertiaryLabelColor

    let right = NSView()
    for subview in [heading, scroll, empty] {
      subview.translatesAutoresizingMaskIntoConstraints = false
      right.addSubview(subview)
    }
    NSLayoutConstraint.activate([
      heading.topAnchor.constraint(equalTo: right.topAnchor, constant: 44),
      heading.leadingAnchor.constraint(equalTo: right.leadingAnchor, constant: 24),
      scroll.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 8),
      scroll.leadingAnchor.constraint(equalTo: right.leadingAnchor, constant: 8),
      scroll.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -8),
      scroll.bottomAnchor.constraint(equalTo: right.bottomAnchor, constant: -8),
      empty.centerXAnchor.constraint(equalTo: right.centerXAnchor),
      empty.centerYAnchor.constraint(equalTo: right.centerYAnchor),
    ])

    let root = NSView()
    for subview in [sidebar, right] {
      subview.translatesAutoresizingMaskIntoConstraints = false
      root.addSubview(subview)
    }
    NSLayoutConstraint.activate([
      sidebar.topAnchor.constraint(equalTo: root.topAnchor),
      sidebar.bottomAnchor.constraint(equalTo: root.bottomAnchor),
      sidebar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
      sidebar.widthAnchor.constraint(equalToConstant: 260),
      right.topAnchor.constraint(equalTo: root.topAnchor),
      right.bottomAnchor.constraint(equalTo: root.bottomAnchor),
      right.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
      right.trailingAnchor.constraint(equalTo: root.trailingAnchor),
    ])
    return root
  }

  @objc private func browse() { onBrowse?() }

  @objc private func rowClicked() {
    guard table.clickedRow >= 0 else { return }
    onOpen?(recents[table.clickedRow])
  }

  // MARK: table

  func numberOfRows(in tableView: NSTableView) -> Int { recents.count }

  func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
    let id = NSUserInterfaceItemIdentifier("recent")
    let cell = tableView.makeView(withIdentifier: id, owner: self) as? RecentCellView ?? {
      let created = RecentCellView()
      created.identifier = id
      return created
    }()
    let path = recents[row]
    cell.configure(path: path)
    cell.onRemove = { [weak self] in
      ProjectStore.removeRecent(path)
      self?.reload()
    }
    return cell
  }
}

extension String {
  var abbreviatingHome: String { (self as NSString).abbreviatingWithTildeInPath }
}
