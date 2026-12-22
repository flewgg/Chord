import AppKit

enum MainMenu {
    static let scales: [(title: String, scale: Double)] = [
        (String(localized: "Actual Size"), 1),
        (String(localized: "1.5×"), 1.5),
        (String(localized: "2×"), 2),
    ]
    static let clearnesses: [(title: String, clearness: Float)] = [
        (String(localized: "Solid White"), 0),
        (String(localized: "Frosted"), 0.5),
        (String(localized: "Clear"), 1),
    ]

    private static let displayLister = DisplayLister()

    static func make() -> NSMenu {
        let mainMenu = NSMenu()
        let application = NSMenu(title: ProcessInfo.processInfo.processName)
        application.addItem(quitItem())
        mainMenu.addItem(submenuItem(application))

        let view = NSMenu(title: String(localized: "View"))
        view.items = viewItems()
        mainMenu.addItem(submenuItem(view))
        return mainMenu
    }

    static func contextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.items = viewItems() + [.separator(), quitItem()]
        return menu
    }

    private static func viewItems() -> [NSMenuItem] {
        let sizes = scales.enumerated().map { index, option in
            let item = NSMenuItem(
                title: option.title, action: #selector(AppDelegate.selectScale(_:)), keyEquivalent: "\(index + 1)"
            )
            item.tag = index
            return item
        }

        let controls = NSMenuItem(
            title: String(localized: "Show Controls"), action: #selector(AppDelegate.toggleControls(_:)), keyEquivalent: ""
        )
        let displays = NSMenu(title: String(localized: "Display"))
        displays.delegate = displayLister
        return [controls, .separator()] + sizes + [
            .separator(),
            choice(String(localized: "Finish"), of: Finish.allCases.map(\.name), action: #selector(AppDelegate.selectFinish(_:))),
            choice(
                String(localized: "Clearness"), of: clearnesses.map(\.title), action: #selector(AppDelegate.selectClearness(_:))
            ),
            submenuItem(displays),
        ]
    }

    /// Each item carries its place in the list as its tag.
    private static func choice(_ title: String, of names: [String], action: Selector) -> NSMenuItem {
        let menu = NSMenu(title: title)
        for (index, name) in names.enumerated() {
            let item = NSMenuItem(title: name, action: action, keyEquivalent: "")
            item.tag = index
            menu.addItem(item)
        }
        return submenuItem(menu)
    }

    private static func quitItem() -> NSMenuItem {
        NSMenuItem(
            title: String(localized: "Quit \(ProcessInfo.processInfo.processName)"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
    }

    private static func submenuItem(_ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }
}

/// Displays come and go, so the list of them is made each time it opens.
private final class DisplayLister: NSObject, NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.items = NSScreen.screens.map { screen in
            let item = NSMenuItem(
                title: screen.localizedName, action: #selector(AppDelegate.selectDisplay(_:)), keyEquivalent: ""
            )
            item.representedObject = screen.identifier
            return item
        }
    }
}
