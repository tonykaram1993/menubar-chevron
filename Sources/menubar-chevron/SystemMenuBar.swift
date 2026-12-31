import AppKit

/// The menu bar settings of this Mac.
@MainActor
final class SystemMenuBar: MenuBar {
    private static let allowKey = "trackedApplications"
    private static let orderKey = "TrailingItemPreferredPositions"
    /// Icons that aren't the user's to hide: warnings from macOS, and the built-in ones listed separately.
    private static let skipped = BuiltInItem.owners.union([
        "com.apple.accessibility.AXVisualSupportAgent", "com.apple.ScriptMonitor",
    ])

    private let ownID = Bundle.main.bundleIdentifier
    private var apps: [String: URL] = [:]
    private var pending: Task<Void, Never>?

    var hasAccess: Bool { ProtectedFile.allowList.isAccessible && ProtectedFile.order.isAccessible }

    func renewAccess() {
        ProtectedFile.allowList.renewAccess()
        ProtectedFile.order.renewAccess()
    }

    var isSettingsOpen: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").isEmpty
    }

    // MARK: Items

    func items() -> [MenuBarItem] {
        BuiltInItem.allCases.filter(\.isAvailable).map(\.item) + appItems()
    }

    private func appItems() -> [MenuBarItem] {
        let names = positions().keys
        return (allowList?.entries ?? [])
            .compactMap { entry in
                guard entry.id != ownID, !Self.skipped.contains(entry.id), let app = app(for: entry.id),
                    Bundle(url: app)?.bundleIdentifier != ownID
                else { return nil }
                let owners = ([entry.id] + entry.owners).map(Self.ownerName)
                let own = names.filter { name in owners.contains { name.hasPrefix("status:\($0)::") } }
                return MenuBarItem(
                    id: entry.id, name: Self.name(of: app), group: .app,
                    positionNames: own.isEmpty ? ["status:\(owners.last ?? entry.id)::Item-0"] : own.sorted(),
                    isOn: entry.isAllowed, value: entry.isAllowed ? 1 : 0, shownValue: 1)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private static func name(of app: URL) -> String {
        let name = FileManager.default.displayName(atPath: app.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    /// Positions name an app by its bundle ID, or by its program if it isn't signed by a known developer.
    private static func ownerName(_ location: String) -> String {
        guard let url = URL(string: location), url.isFileURL else { return location }
        return url.lastPathComponent
    }

    /// The app behind an entry. Nil once it's deleted.
    func app(for id: String) -> URL? {
        if let known = apps[id], FileManager.default.fileExists(atPath: known.path) { return known }
        var url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        if let binary = URL(string: id), binary.isFileURL {
            var folder = binary.deletingLastPathComponent()
            while folder.path != "/", folder.pathExtension != "app" { folder.deleteLastPathComponent() }
            url = [folder, binary].first { $0.path != "/" && FileManager.default.fileExists(atPath: $0.path) }
        }
        apps[id] = url
        return url
    }

    private var allowList: AllowList? {
        (ProtectedFile.allowList.value(Self.allowKey) as? Data).flatMap(AllowList.init)
    }

    func apply(_ changes: [Change]) -> Bool {
        var isDone = true
        var apps: [Change] = []
        for change in changes {
            if let item = BuiltInItem(id: change.id) {
                isDone = item.apply(change) && isDone
            } else {
                apps.append(change)
            }
        }
        guard !apps.isEmpty else { return isDone }
        guard var list = allowList else { return false }
        for change in apps { list.set(change.id, isAllowed: change.isOn) }
        guard let data = list.data else { return false }
        return ProtectedFile.allowList.set(data as CFData, for: Self.allowKey) && isDone
    }

    // MARK: Positions

    func positions() -> [String: Double] {
        ProtectedFile.order.value(Self.orderKey) as? [String: Double] ?? [:]
    }

    func move(_ positions: [String: Double]) {
        // Nothing to add to means it couldn't be read: writing would lose the order of all icons.
        let current = self.positions()
        guard !current.isEmpty else { return }
        _ = ProtectedFile.order.set(current.merging(positions) { $1 } as CFDictionary, for: Self.orderKey)
    }

    // MARK: Changes

    /// Calls back after the user moved an icon, an app added one, or a switch in System Settings changed.
    func watch(_ onChange: @escaping () -> Void) {
        let changed = { [weak self] in
            guard let self else { return }
            pending?.cancel()
            pending = Task {
                // A drag ends with several changes, and an icon mustn't disappear while it's held.
                repeat {
                    try? await Task.sleep(for: .milliseconds(300))
                } while NSEvent.pressedMouseButtons != 0 && !Task.isCancelled
                if !Task.isCancelled { onChange() }
            }
        }
        ProtectedFile.allowList.watch(Self.allowKey, onChange: changed)
        ProtectedFile.order.watch(Self.orderKey, onChange: changed)
    }
}
