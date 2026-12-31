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
        /// The settings to put back for the items this turned off.
        var restore: [String: Setting] = [:]
    }

    private(set) var items: [MenuBarItem] = []
    private(set) var isRevealed = false
    private var memory: Memory
    @ObservationIgnored private var lastPositions: [String: Double]?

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
        sync()
    }

    func put(_ item: MenuBarItem, _ place: Place) {
        sync()
        guard let item = items.first(where: { $0.id == item.id }) else { return }
        if place == .off {
            memory.off.insert(item.id)
        } else {
            let wasOff = self.place(of: item) == .off
            memory.off.remove(item.id)
            if place == .hidden { memory.hidden.insert(item.id) } else { memory.hidden.remove(item.id) }
            // Choosing Shown for an icon that is only there while in use shows it all the time.
            let isUpgrade = !wasOff && place == .shown && item.isOnlyWhenActive
            if isUpgrade || (wasOff && memory.restore[item.id] == nil) {
                memory.restore[item.id] = .init(value: item.shownValue)
            }
            if let positions = Positions(menuBar.positions(), chevron: chevron) { align(positions, new: item) }
        }
        applyPlaces()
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

    /// macOS puts the icon of a new app at the far left, behind the chevron. On the first launch
    /// everything stays where it is.
    private func meetNewItems(_ positions: Positions) {
        let isFirstLaunch = memory.known.isEmpty
        for item in items where memory.known.insert(item.id).inserted {
            let isRight = item.positionNames.contains { positions.isLeft($0) == false }
            if !isFirstLaunch, item.group == .app, !isRight { memory.hidden.insert(item.id) }
        }
    }

    /// macOS only writes a new position for icons in the menu bar, so the positions of the others say
    /// nothing about where the user wants them. It also puts a second icon of an app at the far left, which
    /// is no drag either.
    private func followDrags(_ positions: Positions, since last: [String: Double]) {
        for item in items where item.isOn {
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
        var moved: [String: Double] = [:]
        for item in items where item.isOn || memory.restore[item.id] != nil {
            let isHidden = memory.hidden.contains(item.id)
            let misplaced = item.positionNames.filter {
                positions.isLeft($0).map { $0 != isHidden } ?? (item.group == .builtIn || item.id == new?.id)
            }
            if !misplaced.isEmpty { moved.merge(positions.place(misplaced, left: isHidden)) { $1 } }
        }
        if !moved.isEmpty { menuBar.move(moved) }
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
        guard !changes.isEmpty else { return }
        if menuBar.apply(changes) {
            for change in changes where change.isOn { memory.restore[change.id] = nil }
            save(memory)
        }
        items = menuBar.items()
    }
}
