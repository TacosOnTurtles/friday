import AppKit

@MainActor
final class Delegate: NSObject, NSApplicationDelegate {
    var chat: ChatWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // ./friday update switches this.
        let chat = ChatWindow(updated: UserDefaults.standard.bool(forKey: "updated"))
        self.chat = chat
        chat.window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
}

/// Copy, paste and quit work only if the menu has them.
@MainActor
func makeMenu() -> NSMenu {
    let bar = NSMenu()
    let app = NSMenu()
    app.addItem(withTitle: "Quit Friday Practice", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    let edit = NSMenu(title: "Edit")
    edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
    for menu in [app, edit] {
        let item = NSMenuItem()
        item.submenu = menu
        bar.addItem(item)
    }
    return bar
}

let words = CommandLine.arguments
if words.count == 3, words[1] == "--check-hands" { checkHands(plans: words[2]) }
let app = NSApplication.shared
if words.count == 3, words[1] == "--check" {
    // Never shows on the screen. Saves a picture before and after.
    let chat = ChatWindow()
    try chat.savePicture(to: words[2] + "/before.png")
    let wrong = chat.tryItself()
    try chat.savePicture(to: words[2] + "/after.png")
    print(wrong.isEmpty ? "The window works." : wrong.joined(separator: "\n"))
    exit(wrong.isEmpty ? 0 : 1)
}
app.setActivationPolicy(.regular)
app.mainMenu = makeMenu()
let delegate = Delegate()
app.delegate = delegate
app.run()
