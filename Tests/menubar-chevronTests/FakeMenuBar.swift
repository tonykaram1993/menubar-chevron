@testable import menubar_chevron

/// A menu bar in memory. Positions are distances from the right edge, as on macOS.
@MainActor
final class FakeMenuBar: MenuBar {
    static let chevron = "status:menubar-chevron::chevron"

    var all: [MenuBarItem]
    var order: [String: Double]
    var isSettingsOpen = false
    var fails = false
    var writes = 0
    var moves = 0
    /// macOS puts icons back where they were.
    var ignoresMoves = false
    /// What the next launch would find.
    var saved = IconManager.Memory()

    /// Lists items from left to right. A dash marks one that is off.
    init(_ names: String...) {
        all = []
        order = [:]
        for (index, name) in names.enumerated() {
            let position = Double(names.count - index) * 100
            if name == "<" { order[Self.chevron] = position; continue }
            let id = name.replacing("-", with: "")
            add(id, isOn: !name.hasPrefix("-"), position: position)
        }
    }

    func add(_ id: String, isOn: Bool = true, position: Double?) {
        let isBuiltIn = ["Sound", "WiFi"].contains(id)
        let name = isBuiltIn ? "module:\(id)" : "status:\(id)::Item-0"
        all.append(
            MenuBarItem(
                id: id, name: id, group: isBuiltIn ? .builtIn : .app, positionNames: [name], isOn: isOn,
                value: isBuiltIn ? (isOn ? 2 : 8) : (isOn ? 1 : 0), shownValue: isBuiltIn ? 18 : 1))
        order[name] = position
    }

    func launch(_ memory: IconManager.Memory = .init()) -> IconManager {
        let icons = IconManager(menuBar: self, chevron: Self.chevron, memory: memory) { self.saved = $0 }
        icons.sync()
        return icons
    }

    /// The icons in the menu bar, from left to right.
    var visible: [String] {
        let shown = all.filter(\.isOn).flatMap { item in item.positionNames.map { (item.id, order[$0] ?? .infinity) } }
        return (shown + [("<", order[Self.chevron]!)]).sorted { $0.1 > $1.1 }.map(\.0)
    }

    func items() -> [MenuBarItem] { all }
    func positions() -> [String: Double] { order }

    func move(_ positions: [String: Double]) {
        moves += 1
        if !ignoresMoves { order.merge(positions) { $1 } }
    }

    func apply(_ changes: [Change]) -> Bool {
        guard !fails else { return false }
        writes += 1
        for change in changes {
            guard let index = all.firstIndex(where: { $0.id == change.id }) else { continue }
            all[index].isOn = change.isOn
            all[index].value = change.isOn ? change.value : (all[index].group == .builtIn ? 8 : 0)
        }
        return true
    }
}

extension IconManager {
    func place(_ id: String) -> Place { place(of: items.first { $0.id == id }!) }
    func put(_ id: String, _ place: Place) { put(items.first { $0.id == id }!, place) }
}
