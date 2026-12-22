import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private let preferences = Preferences()
    private lazy var block = BlockWindowController(finish: preferences.finish)
    private lazy var controls = ControlsPanel(preferences: preferences)

    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.run()
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApplication.shared.mainMenu = MainMenu.make()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let contextMenu = MainMenu.contextMenu()
        block.window!.contentView!.menu = contextMenu
        controls.contentView!.menu = contextMenu
        block.controls = controls
        block.onSkip = { [preferences] in preferences.finish = $0 }
        configureBlock()
        block.present(on: NSScreen.screens.first { $0.identifier == preferences.display } ?? .main!)
        showOrHideControls()
        preferences.onChange = { [weak self] in
            self?.configureBlock()
            self?.showOrHideControls()
        }
    }

    private func configureBlock() {
        block.scale = preferences.scale
        block.finish = preferences.finish
        block.clearness = preferences.clearness
        controls.refresh()
    }

    private func showOrHideControls() {
        if preferences.showsControls {
            controls.show(beside: block.window!)
        } else {
            controls.hide()
        }
    }

    @objc func toggleControls(_ sender: Any?) {
        preferences.showsControls.toggle()
    }

    @objc func selectScale(_ sender: NSMenuItem) {
        preferences.scale = MainMenu.scales[sender.tag].scale
    }

    @objc func selectFinish(_ sender: NSMenuItem) {
        preferences.finish = Finish.allCases[sender.tag]
    }

    @objc func selectClearness(_ sender: NSMenuItem) {
        preferences.clearness = MainMenu.clearnesses[sender.tag].clearness
    }

    @objc func selectDisplay(_ sender: NSMenuItem) {
        guard let identifier = sender.representedObject as? String,
              let screen = NSScreen.screens.first(where: { $0.identifier == identifier }) else { return }
        preferences.display = identifier
        block.present(on: screen)
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(toggleControls(_:)):
            menuItem.title = preferences.showsControls ? String(localized: "Hide Controls") : String(localized: "Show Controls")
        case #selector(selectScale(_:)):
            menuItem.state = MainMenu.scales[menuItem.tag].scale == preferences.scale ? .on : .off
        case #selector(selectFinish(_:)):
            menuItem.state = Finish.allCases[menuItem.tag] == preferences.finish ? .on : .off
        case #selector(selectClearness(_:)):
            menuItem.state = MainMenu.clearnesses[menuItem.tag].clearness == preferences.clearness ? .on : .off
        case #selector(selectDisplay(_:)):
            menuItem.state = menuItem.representedObject as? String == block.window!.screen?.identifier ? .on : .off
        default:
            break
        }
        return true
    }
}
