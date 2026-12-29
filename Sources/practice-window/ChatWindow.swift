import AppKit
import FridayCore
import PretendApps

/// A real window around the pretend chat. It has no network code: Send only adds the words to the chat on the right.
@MainActor
final class ChatWindow: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate, NSSearchFieldDelegate {
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 760, height: 520),
        styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)

    private let chat = PretendChat.forPracticeWindow()
    private let search = NSSearchField()
    private let table = NSTableView()
    private let heading = NSTextField(labelWithString: "")
    private let messages = NSStackView()
    private let message = NSTextField()
    private let send = NSButton(title: "Send", target: nil, action: nil)
    private let count = NSTextField(labelWithString: "")
    private var rows: [Item] = []
    private var openRow: Int?
    private var isUpdating = false

    /// `updated` gives the message box and the button new names, as an app update can.
    init(updated: Bool = false) {
        super.init()
        if updated {
            chat.messageName = "Write a message"
            chat.sendName = "Send message"
            send.title = chat.sendName
        }
        window.title = "Friday Practice"
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 560, height: 360)
        build()
        show()
        window.center()
    }

    // MARK: Layout

    private func build() {
        let banner = NSTextField(labelWithString: "Practice window. Everyone here is made up, and Send sends nothing.")
        banner.textColor = .secondaryLabelColor

        search.placeholderString = "Search"
        search.setAccessibilityLabel("Search")
        search.delegate = self

        table.addTableColumn(NSTableColumn(identifier: .init("chat")))
        table.headerView = nil
        table.rowHeight = 34
        table.style = .sourceList
        table.setAccessibilityLabel("Chats")
        table.dataSource = self
        table.delegate = self
        let list = NSScrollView()
        list.documentView = table
        list.hasVerticalScroller = true

        heading.font = .boldSystemFont(ofSize: 18)
        heading.setAccessibilityRole(.init(rawValue: "AXHeading"))
        messages.orientation = .vertical
        messages.alignment = .leading
        message.placeholderString = chat.messageName
        message.setAccessibilityLabel(chat.messageName)
        message.delegate = self
        message.target = self
        message.action = #selector(returnPressed)
        // Only Return sends. Clicking elsewhere must not.
        (message.cell as? NSTextFieldCell)?.sendsActionOnEndEditing = false
        send.target = self
        send.action = #selector(sendPressed)
        count.textColor = .secondaryLabelColor

        let left = NSStackView(views: [search, list])
        left.orientation = .vertical
        let writing = NSStackView(views: [message, send])
        let space = NSView()
        space.setContentHuggingPriority(.init(1), for: .vertical)
        let right = NSStackView(views: [heading, messages, space, writing, count])
        right.orientation = .vertical
        right.alignment = .leading
        let both = NSStackView(views: [left, right])
        both.alignment = .top
        both.spacing = 16
        let all = NSStackView(views: [banner, both])
        all.orientation = .vertical
        all.alignment = .leading
        all.edgeInsets = NSEdgeInsets(top: 12, left: 16, bottom: 16, right: 16)

        window.contentView = all
        NSLayoutConstraint.activate([
            left.widthAnchor.constraint(equalToConstant: 230),
            search.widthAnchor.constraint(equalTo: left.widthAnchor),
            list.widthAnchor.constraint(equalTo: left.widthAnchor),
            both.widthAnchor.constraint(equalTo: all.widthAnchor, constant: -32),
            left.heightAnchor.constraint(equalTo: both.heightAnchor),
            right.heightAnchor.constraint(equalTo: both.heightAnchor),
            right.widthAnchor.constraint(equalTo: both.widthAnchor, constant: -(230 + both.spacing)),
            writing.widthAnchor.constraint(equalTo: right.widthAnchor),
        ])
    }

    // MARK: Showing what the chat says

    private func show() {
        isUpdating = true
        defer { isUpdating = false }
        let items = chat.screen.items
        let newRows = items.filter { $0.kind == .row }
        if newRows != rows {
            rows = newRows
            table.reloadData()
            // Keep the open chat marked, wherever it is now.
            let place = rows.firstIndex { $0.id == openRow }
            table.selectRowIndexes(place.map { [$0] } ?? [], byExtendingSelection: false)
        }
        let title = items.first { $0.kind == .title }?.name
        heading.stringValue = title ?? ""
        heading.isHidden = title == nil
        messages.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for text in items where text.kind == .text {
            messages.addArrangedSubview(NSTextField(labelWithString: text.name))
        }
        let box = items.first { $0.kind == .field && $0.name == chat.messageName }
        if message.stringValue != box?.value ?? "" { message.stringValue = box?.value ?? "" }
        message.isHidden = title == nil
        send.isHidden = title == nil
        count.stringValue = "Pretend messages sent: \(chat.sent.count)"
    }

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let cell = NSTableCellView()
        let name = NSTextField(labelWithString: rows[row].name)
        name.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(name)
        cell.textField = name
        NSLayoutConstraint.activate([
            name.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
            name.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    // MARK: What you do

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !isUpdating, rows.indices.contains(table.selectedRow), let id = rows[table.selectedRow].id else { return }
        openRow = id
        try? chat.press(id)
        show()
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        let name = field === search ? "Search" : chat.messageName
        guard let id = chat.screen.items.first(where: { $0.kind == .field && $0.name == name })?.id else { return }
        try? chat.clear(id)
        try? chat.type(field.stringValue, into: id)
        show()
    }

    @objc private func returnPressed() { sendPressed() }

    @objc private func sendPressed() {
        guard let id = chat.screen.items.first(where: { $0.kind == .button && $0.name == chat.sendName })?.id else { return }
        try? chat.press(id)
        show()
    }

    // MARK: Checking the window without a person

    /// Uses the window's own controls to message Maya, and says what went wrong, if anything.
    func tryItself() -> [String] {
        var wrong: [String] = []
        func check(_ ok: Bool, _ what: String) { if !ok { wrong.append(what) } }
        let visible = table.rows(in: table.visibleRect)
        guard let maya = rows.firstIndex(where: { $0.name == "Maya" }) else { return ["Maya is missing"] }
        check(!visible.contains(maya) && visible.length > 3, "Maya should start off the screen; rows \(visible) show")
        table.scrollRowToVisible(maya)
        table.selectRowIndexes([maya], byExtendingSelection: false)
        check(heading.stringValue == "Maya", "Maya's chat didn't open")
        message.stringValue = "See you at 6"
        controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: message))
        check(chat.drafts == [.init(to: "Maya", text: "See you at 6")], "the words didn't reach the chat")
        check(chat.sent.isEmpty, "it sent too early")
        window.contentView?.layoutSubtreeIfNeeded()
        check(message.frame.width > 300, "the message box is too narrow: \(message.frame.width)")
        send.performClick(nil)
        check(chat.sent == [.init(to: "Maya", text: "See you at 6")], "Send didn't work")
        check(message.stringValue.isEmpty, "the box isn't empty after Send")
        search.stringValue = "alex"
        controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: search))
        check(rows.map(\.name) == ["Alex", "Alex"], "search should show two people called Alex")
        return wrong
    }

    var sent: [PretendChat.Sent] { chat.sent }
    var names: Set<String> { Set(rows.map(\.name)) }

    func savePicture(to path: String) throws {
        guard let view = window.contentView else { return }
        view.layoutSubtreeIfNeeded()
        guard let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: picture)
        // The view itself has no background; the window draws that.
        let whole = NSImage(size: view.bounds.size, flipped: false) { area in
            view.effectiveAppearance.performAsCurrentDrawingAppearance {
                NSColor.windowBackgroundColor.setFill()
                area.fill()
            }
            return picture.draw(in: area, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        guard let data = whole.tiffRepresentation else { return }
        try NSBitmapImageRep(data: data)?.representation(using: .png, properties: [:])?.write(to: URL(filePath: path))
    }
}
