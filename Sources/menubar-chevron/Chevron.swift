import AppKit
import SwiftUI

/// The chevron in the menu bar. A click shows or hides the icons left of it, a right-click opens the list.
@MainActor
final class Chevron: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    /// macOS keeps its position under this name.
    private static let autosaveName = "chevron"
    private static let memoryKey = "icons"

    private let menuBar = SystemMenuBar()
    private lazy var icons = IconManager(
        menuBar: menuBar, chevron: Self.positionName, memory: Self.savedMemory(), save: Self.save)
    private var item: NSStatusItem?
    private var popover: NSPopover?
    private var popoverClosed = Date.distantPast
    private var setup: NSWindow?
    private var signals: [any DispatchSourceSignal] = []

    /// macOS goes by the name of the program, because the app isn't signed by a known developer.
    private static var positionName: String {
        "status:\(Bundle.main.executableURL!.lastPathComponent)::\(autosaveName)"
    }

    // MARK: Launch and quit

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = Self.autosaveName
        item.button?.image = NSImage(systemSymbolName: "chevron.left", accessibilityDescription: "Show or hide icons")
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        self.item = item
        quitOnSignals()
        menuBar.renewAccess()
        if menuBar.hasAccess { start() } else { showSetup() }
    }

    func applicationWillTerminate(_ notification: Notification) { icons.restoreAll() }

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !menuBar.hasAccess { showSetup() }
        return false
    }

    private func start() {
        menuBar.watch { [weak self] in self?.icons.sync() }
        icons.sync()
    }

    /// `kill` and Ctrl-C quit like the menu does, so no icon stays off.
    private func quitOnSignals() {
        signals = [SIGTERM, SIGINT].map { number in
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { NSApp.terminate(nil) }
            source.resume()
            return source
        }
    }

    private static func savedMemory() -> IconManager.Memory {
        let data = UserDefaults.standard.data(forKey: memoryKey)
        return data.flatMap { try? JSONDecoder().decode(IconManager.Memory.self, from: $0) } ?? .init()
    }

    private static func save(_ memory: IconManager.Memory) {
        UserDefaults.standard.set(try? JSONEncoder().encode(memory), forKey: memoryKey)
        // A crash right after must not lose it.
        CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication)
    }

    // MARK: Clicks

    @objc private func clicked() {
        guard menuBar.hasAccess else { return showSetup() }
        let event = NSApp.currentEvent
        let isRightClick = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        // The click that opens the list again would first have closed it.
        let wasOpen = Date.now.timeIntervalSince(popoverClosed) < 0.4
        if isRightClick {
            if !wasOpen { showList() }
        } else {
            icons.sync()
            if !icons.isRevealed, icons.hiddenCount == 0 {
                if !wasOpen { showHint() }
            } else {
                icons.toggleReveal()
            }
        }
    }

    private func showList() {
        setup?.close()
        icons.sync()
        show(ListInMenuBar(icons: icons, menuBar: menuBar, login: LoginItem()))
    }

    private func showHint() {
        show(
            Text("Nothing is hidden yet. Hold **⌘** and drag an icon to the left of the chevron to hide it.")
                .fixedSize(horizontal: false, vertical: true).frame(width: 240).padding(14))
    }

    private func show(_ content: some View) {
        guard let button = item?.button else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.delegate = self
        let controller = NSHostingController(rootView: content)
        popover.contentViewController = controller
        // Without its size up front, macOS puts it in the wrong place and doesn't correct that.
        popover.contentSize = controller.sizeThatFits(in: NSSize(width: 1000, height: 1000))
        self.popover = popover
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func popoverWillClose(_ notification: Notification) { popoverClosed = .now }

    // MARK: Setup

    private func showSetup() {
        let window = setup ?? NSWindow(
            contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "Menu Bar Chevron"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(
            rootView: SetupView(
                isAllowListReady: ProtectedFile.allowList.isAccessible,
                isOrderReady: ProtectedFile.order.isAccessible,
                onAllowList: { [weak self] in self?.allow(.allowList) },
                onOrder: { [weak self] in self?.allow(.order) },
                onDone: { [weak self] in self?.setup?.close() },
                onQuit: { NSApp.terminate(nil) }))
        if setup == nil { window.center() }
        setup = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func allow(_ file: ProtectedFile) {
        file.requestAccess()
        if menuBar.hasAccess { start() }
        showSetup()
    }
}

/// The list, kept up to date with the menu bar.
private struct ListInMenuBar: View {
    let icons: IconManager
    let menuBar: SystemMenuBar
    let login: LoginItem

    var body: some View {
        IconList(
            items: icons.items, place: icons.place, icon: icon, onChoose: icons.put,
            startsAtLogin: login.isOn, onStartAtLogin: login.set,
            onQuit: { NSApp.terminate(nil) })
    }

    private func icon(_ item: MenuBarItem) -> NSImage? {
        if item.group == .app { return menuBar.app(for: item.id).map { NSWorkspace.shared.icon(forFile: $0.path) } }
        return BuiltInItem(id: item.id)?.image
    }
}
