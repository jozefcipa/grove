import AppKit

/// Titled, editable table with + / − buttons: the building block of the Git Links settings.
final class ListEditorView: NSView, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {
  struct Column {
    let title: String
    let width: CGFloat
    /// Regex columns are checked while you type; an invalid one turns red (and is ignored).
    var isRegex = false
  }

  var onChange: (([[String]]) -> Void)?
  private(set) var rows: [[String]] = []

  private let columns: [Column]
  private let table = NSTableView()

  init(title: String, hint: String, columns: [Column], tableHeight: CGFloat = 110) {
    self.columns = columns
    super.init(frame: .zero)

    let heading = NSTextField(labelWithString: title)
    heading.font = .systemFont(ofSize: 13, weight: .semibold)
    let hintLabel = NSTextField(wrappingLabelWithString: hint)
    hintLabel.font = .systemFont(ofSize: 11)
    hintLabel.textColor = .secondaryLabelColor

    for (index, column) in columns.enumerated() {
      let tableColumn = NSTableColumn(identifier: .init("c\(index)"))
      tableColumn.title = column.title
      tableColumn.width = column.width
      tableColumn.minWidth = 60
      table.addTableColumn(tableColumn)
    }
    table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
    table.usesAlternatingRowBackgroundColors = true
    table.rowHeight = 22
    table.dataSource = self
    table.delegate = self
    let scroll = NSScrollView()
    scroll.documentView = table
    scroll.hasVerticalScroller = true
    scroll.borderType = .bezelBorder

    let buttons = NSSegmentedControl(
      images: [
        NSImage(systemSymbolName: "plus", accessibilityDescription: "Add")!,
        NSImage(systemSymbolName: "minus", accessibilityDescription: "Remove")!,
      ], trackingMode: .momentary, target: self, action: #selector(segmentClicked(_:)))
    buttons.segmentStyle = .rounded
    buttons.controlSize = .small

    let stack = NSStackView(views: [heading, hintLabel, scroll, buttons])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 6
    stack.translatesAutoresizingMaskIntoConstraints = false
    addSubview(stack)
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: topAnchor),
      stack.bottomAnchor.constraint(equalTo: bottomAnchor),
      stack.leadingAnchor.constraint(equalTo: leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: trailingAnchor),
      scroll.widthAnchor.constraint(equalTo: stack.widthAnchor),
      hintLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
      scroll.heightAnchor.constraint(equalToConstant: tableHeight),
    ])
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func setRows(_ newRows: [[String]]) {
    rows = newRows
    table.reloadData()
  }

  @objc private func segmentClicked(_ sender: NSSegmentedControl) {
    if sender.selectedSegment == 0 { addRow() } else { removeRow() }
  }

  @objc private func addRow() {
    rows.append(Array(repeating: "", count: columns.count))
    table.reloadData()
    table.editColumn(0, row: rows.count - 1, with: nil, select: true)
    onChange?(rows)
  }

  @objc private func removeRow() {
    guard table.selectedRow >= 0 else { return }
    rows.remove(at: table.selectedRow)
    table.reloadData()
    onChange?(rows)
  }

  // MARK: table

  func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

  func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
    guard let tableColumn, let index = table.tableColumns.firstIndex(of: tableColumn) else { return nil }
    let field = tableView.makeView(withIdentifier: tableColumn.identifier, owner: self) as? NSTextField ?? {
      let created = NSTextField()
      created.identifier = tableColumn.identifier
      created.isBordered = false
      created.drawsBackground = false
      created.isEditable = true
      created.focusRingType = .none
      created.lineBreakMode = .byTruncatingTail
      created.delegate = self
      return created
    }()
    field.font = columns[index].isRegex || index == columns.count - 1 && columns.count > 1
      ? .monospacedSystemFont(ofSize: 11, weight: .regular) : .systemFont(ofSize: 12)
    field.stringValue = rows[row][index]
    paint(field, column: index)
    return field
  }

  func controlTextDidEndEditing(_ notification: Notification) {
    guard let field = notification.object as? NSTextField else { return }
    let row = table.row(for: field), column = table.column(for: field)
    guard row >= 0, column >= 0, rows[row][column] != field.stringValue else { return }
    rows[row][column] = field.stringValue
    paint(field, column: column)
    onChange?(rows)
  }

  private func paint(_ field: NSTextField, column: Int) {
    let invalid = columns[column].isRegex && !field.stringValue.isEmpty
      && (try? NSRegularExpression(pattern: field.stringValue)) == nil
    field.textColor = invalid ? .systemRed : .labelColor
  }
}
