import Foundation
import Observation

/// Decides which icons are on. The icons left of the chevron are hidden: they are off until the user
/// asks to see them.
@MainActor
@Observable
final class IconManager {
    enum Place: String, CaseIterable {
        case shown = "Shown"
        case hidden = "Hidden"
        case off = "Off"
    }

    /// What has to outlast a restart or a crash.
    struct Memory: Codable, Equatable {
        struct Setting: Codable, Equatable { var value: Int? }

        var hidden: Set<String> = []
        var off: Set<String> = []
        /// Every item seen so far. A new app isn't in it.
        var known: Set<String> = []
        /// Items that were off in macOS until the user turned them on here.
        var turnedOn: Set<String> = []
        /// The settings to put back for the items this turned off.
        var restore: [String: Setting] = [:]
    }

    private(set) var items: [MenuBarItem] = []
    private(set) var isRevealed = false
    private var memory: Memory
    @ObservationIgnored private var lastPositions: [String: Double]?
    @ObservationIgnored private var lastMove: [String: Double] = [:]
    @ObservationIgnored private var lastOn: Set<String> = []

    private let menuBar: any MenuBar
    private let chevron: String
    private let save: @MainActor (Memory) -> Void

    init(menuBar: any MenuBar, chevron: String, memory: Memory, save: @escaping @MainActor (Memory) -> Void) {
        self.menuBar = menuBar
        self.chevron = chevron
        self.memory = memory
        self.save = save
    }

    var hiddenCount: Int { items.count { place(of: $0) == .hidden } }

    func place(of item: MenuBarItem) -> Place {
        let isOn = item.isOn || memory.restore[item.id] != nil
        if memory.off.contains(item.id) || !isOn { return .off }
        return memory.hidden.contains(item.id) ? .hidden : .shown
    }

    // MARK: What the user does

    func toggleReveal() {
        isRevealed.toggle()
        lastMove = [:]
        sync()
    }

    func put(_ item: MenuBarItem, _ place: Place) {
        lastMove = [:]
        sync()
        guard let item = items.first(where: { $0.id == item.id }) else { return }
        let current = self.place(of: item)
        // Choosing Shown again for an icon that is only there while in use shows it all the time.
        let isUpgrade = place == .shown && item.isOnlyWhenActive
        guard place != current || isUpgrade else { return }
        if place == .off {
            if memory.turnedOn.remove(item.id) != nil { return turnOffInMacOS(item) }
            memory.off.insert(item.id)
        } else {
            memory.off.remove(item.id)
            if place == .hidden { memory.hidden.insert(item.id) } else { memory.hidden.remove(item.id) }
            if current == .off, memory.restore[item.id] == nil {
                memory.turnedOn.insert(item.id)
                memory.restore[item.id] = .init(value: item.shownValue)
            } else if current == .shown, isUpgrade {
                memory.restore[item.id] = .init(value: item.shownValue)
            }
            if let positions = Positions(menuBar.positions(), chevron: chevron) { align(positions, new: item) }
        }
        applyPlaces()
    }

    /// Leaves an item as macOS had it, so quitting doesn't turn it on.
    private func turnOffInMacOS(_ item: MenuBarItem) {
        memory.restore[item.id] = nil
        save(memory)
        if item.isOn { _ = menuBar.apply([Change(id: item.id, isOn: false)]) }
        refresh()
    }

    // MARK: Keeping up with macOS

    /// Reads the menu bar, takes over what the user dragged across the chevron, and turns icons on or off
    /// to match.
    func sync() {
        items = menuBar.items()
        guard let positions = Positions(menuBar.positions(), chevron: chevron) else { return }
        meetNewItems(positions)
        if let lastPositions { followDrags(positions, since: lastPositions) }
        align(positions)
        applyPlaces()
    }

    /// Puts back everything this turned off. The next launch turns it off again.
    func restoreAll() {
        items = menuBar.items()
        let changes = memory.restore.map { Change(id: $0.key, isOn: true, value: $0.value.value) }
        guard !changes.isEmpty, menuBar.apply(changes) else { return }
        memory.restore = [:]
        save(memory)
    }

    /// macOS puts the icon of a new app at the far left, behind the chevron. The first launch hides nothing.
    private func meetNewItems(_ positions: Positions) {
        let isFirstLaunch = memory.known.isEmpty
        for item in items where memory.known.insert(item.id).inserted {
            let isRight = item.positionNames.contains { positions.isLeft($0) == false }
            if !isFirstLaunch, item.group == .app, !isRight { memory.hidden.insert(item.id) }
        }
    }

    /// macOS only writes a new position for icons in the menu bar, so the positions of the others say
    /// nothing about where the user wants them. An icon that just came on, or a second one of an app, is
    /// where macOS put it.
    private func followDrags(_ positions: Positions, since last: [String: Double]) {
        for item in items where item.isOn && lastOn.contains(item.id) {
            let isHidden = memory.hidden.contains(item.id)
            let crossed = item.positionNames.contains {
                positions.isLeft($0) == !isHidden && positions.all[$0] != last[$0] && (isHidden || last[$0] != nil)
            }
            guard crossed else { continue }
            if isHidden { memory.hidden.remove(item.id) } else { memory.hidden.insert(item.id) }
        }
    }

    /// Moves icons that are on the wrong side of the chevron, such as the other icons of an app when the
    /// user dragged one of them. An icon without a position would show up left of the chevron.
    private func align(_ positions: Positions, new: MenuBarItem? = nil) {
        var positions = positions
        var misplaced: [Bool: [String]] = [:]
        for item in items where item.isOn || memory.restore[item.id] != nil {
            let isHidden = memory.hidden.contains(item.id)
            misplaced[isHidden, default: []] += item.positionNames.filter {
                positions.isLeft($0).map { $0 != isHidden } ?? (item.group == .builtIn || item.id == new?.id)
            }
        }
        // All of a side at once, so they keep their order.
        var moved: [String: Double] = [:]
        for (isHidden, names) in misplaced where !names.isEmpty {
            moved.merge(positions.place(names, left: isHidden)) { $1 }
        }
        // Repeating a move that macOS didn't keep would go on forever.
        if !moved.isEmpty, moved != lastMove {
            menuBar.move(moved)
            lastMove = moved
        }
        lastPositions = positions.all
    }

    private func applyPlaces() {
        var changes: [Change] = []
        for item in items {
            if item.isOn, memory.off.contains(item.id), memory.restore[item.id] != nil, menuBar.isSettingsOpen {
                // The user turned it back on in System Settings.
                memory.off.remove(item.id)
                memory.restore[item.id] = nil
            }
            let isOff = memory.off.contains(item.id) || (memory.hidden.contains(item.id) && !isRevealed)
            if isOff, item.isOn {
                if memory.restore[item.id] == nil { memory.restore[item.id] = .init(value: item.value) }
                changes.append(Change(id: item.id, isOn: false))
            } else if !isOff, let setting = memory.restore[item.id] {
                changes.append(Change(id: item.id, isOn: true, value: setting.value))
            }
        }
        // Saved first, so a crash can't leave an icon off with nothing that knows how to put it back.
        save(memory)
        if !changes.isEmpty, menuBar.apply(changes) {
            for change in changes where change.isOn { memory.restore[change.id] = nil }
            save(memory)
        }
        refresh()
    }

    private func refresh() {
        items = menuBar.items()
        lastOn = Set(items.filter(\.isOn).map(\.id))
    }
}
