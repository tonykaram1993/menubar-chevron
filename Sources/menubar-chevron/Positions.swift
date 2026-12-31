import Foundation

/// Where icons are relative to the chevron. Positions are distances from the right edge.
struct Positions {
    var all: [String: Double]
    let chevron: Double

    init?(_ all: [String: Double], chevron: String) {
        guard let position = all[chevron] else { return nil }
        self.all = all
        self.chevron = position
    }

    func isLeft(_ name: String) -> Bool? {
        all[name].map { $0 > chevron }
    }

    /// Puts icons right next to the chevron, in the order they have, and returns their new positions.
    mutating func place(_ names: [String], left: Bool) -> [String: Double] {
        let others = all.filter { !names.contains($0.key) }.values
        let nearest = left
            ? others.filter { $0 > chevron }.min() ?? chevron + 40
            : others.filter { $0 < chevron }.max() ?? 0
        let (low, high) = left ? (chevron, nearest) : (nearest, chevron)
        let ordered = names.sorted { (all[$0] ?? 0, $0) < (all[$1] ?? 0, $1) }
        let step = (high - low) / Double(ordered.count + 1)
        var placed: [String: Double] = [:]
        for (index, name) in ordered.enumerated() { placed[name] = low + step * Double(index + 1) }
        all.merge(placed) { $1 }
        return placed
    }

    /// The names each app has among `all`. Two apps can claim the same one; the first gets it.
    static func names(of entries: [AllowList.Entry], in all: [String]) -> [String: [String]] {
        var free = Set(all)
        var names: [String: [String]] = [:]
        for entry in entries {
            let owners = ([entry.id] + entry.owners).map(ownerName)
            let own = free.filter { name in owners.contains { name.hasPrefix("status:\($0)::") } }
            free.subtract(own)
            // The name macOS gives an icon when its app doesn't.
            let usual = "status:\(owners.last ?? entry.id)::Item-0"
            names[entry.id] = own.isEmpty && !all.contains(usual) ? [usual] : own.sorted()
        }
        return names
    }

    /// Positions name an app by its bundle ID, or by its program if it isn't signed by a known developer.
    private static func ownerName(_ location: String) -> String {
        guard let url = URL(string: location), url.isFileURL else { return location }
        return url.lastPathComponent
    }
}
