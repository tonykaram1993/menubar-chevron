/// A menu bar icon that macOS can turn on and off: a built-in one, or all icons of one app.
struct MenuBarItem: Identifiable, Equatable {
    enum Group { case builtIn, app }

    let id: String
    let name: String
    let group: Group
    /// The names macOS keeps the positions of its icons under.
    var positionNames: [String]
    var isOn: Bool
    /// The setting as macOS stores it. Nil when macOS uses its default.
    var value: Int?
    /// The setting that always shows the icon.
    let shownValue: Int
    /// On, but macOS only shows it while it's in use.
    var isOnlyWhenActive = false
}

/// A new setting for an item.
struct Change: Equatable {
    let id: String
    let isOn: Bool
    /// What to store when it's on.
    var value: Int?
}

/// The menu bar settings of macOS, or a stand-in for them in tests.
@MainActor
protocol MenuBar: AnyObject {
    func items() -> [MenuBarItem]
    /// Returns whether macOS took all changes.
    func apply(_ changes: [Change]) -> Bool
    /// Distances from the right edge: a larger one is further left.
    func positions() -> [String: Double]
    func move(_ positions: [String: Double])
    /// System Settings is open, so a change made elsewhere is likely the user's own.
    var isSettingsOpen: Bool { get }
}
