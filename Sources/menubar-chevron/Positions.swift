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
}
