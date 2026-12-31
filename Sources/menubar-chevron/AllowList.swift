import Foundation

/// The list behind System Settings > Menu Bar > Allow in the Menu Bar: a property list array that
/// alternates keys and entries. macOS makes the entries. This only turns `isAllowed` on or off and
/// keeps everything else as it was.
struct AllowList {
    struct Entry: Equatable {
        let id: String
        var isAllowed: Bool
        /// The bundle IDs and binaries that draw the icons.
        let owners: [String]
    }

    private var raw: [Any]
    private let format: PropertyListSerialization.PropertyListFormat

    init?(_ data: Data) {
        var format = PropertyListSerialization.PropertyListFormat.binary
        guard let raw = try? PropertyListSerialization.propertyList(from: data, format: &format) as? [Any],
            raw.count.isMultiple(of: 2)
        else { return nil }
        self.raw = raw
        self.format = format
    }

    var data: Data? {
        try? PropertyListSerialization.data(fromPropertyList: raw, format: format, options: 0)
    }

    /// Entries in a form this doesn't know are left out.
    var entries: [Entry] {
        stride(from: 0, to: raw.count, by: 2).compactMap { index in
            guard let id = Self.location(raw[index]), let entry = raw[index + 1] as? [String: Any],
                let isAllowed = entry["isAllowed"] as? Bool
            else { return nil }
            let owners = (entry["menuItemLocations"] as? [Any] ?? []).compactMap(Self.location)
            return Entry(id: id, isAllowed: isAllowed, owners: owners)
        }
    }

    mutating func set(_ id: String, isAllowed: Bool) {
        for index in stride(from: 0, to: raw.count, by: 2) where Self.location(raw[index]) == id {
            guard var entry = raw[index + 1] as? [String: Any], entry["isAllowed"] is Bool else { continue }
            entry["isAllowed"] = isAllowed
            raw[index + 1] = entry
        }
    }

    /// A bundle ID, or a file URL for an app that isn't signed by a known developer.
    private static func location(_ value: Any) -> String? {
        guard let location = value as? [String: Any] else { return nil }
        if let bundle = location["bundle"] as? [String: Any] { return bundle["_0"] as? String }
        let binary = (location["adhocBinary"] as? [String: Any])?["_0"] as? [String: Any]
        return binary?["relative"] as? String
    }
}
