import Foundation
import Testing
@testable import menubar_chevron

struct AllowListTests {
    private static let program = "file:///Applications/Notes%20Bar.app/Contents/MacOS/notes-bar"
    private let raw: [Any] = [
        ["bundle": ["_0": "com.example.chat"]],
        [
            "isAllowed": true, "extra": 7, "location": ["bundle": ["_0": "com.example.chat"]],
            "menuItemLocations": [["bundle": ["_0": "com.example.chat.helper"]]],
        ],
        ["bundle": ["_0": "com.example.notes"]],
        ["isAllowed": false, "menuItemLocations": [["adhocBinary": ["_0": ["relative": program]]]]],
        ["somethingNew": 1], ["isAllowed": true],
    ]

    private func data(_ value: Any, _ format: PropertyListSerialization.PropertyListFormat = .binary) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: value, format: format, options: 0)
    }

    @Test func readsEntries() throws {
        let list = try #require(AllowList(data(raw)))
        #expect(
            list.entries == [
                .init(id: "com.example.chat", isAllowed: true, owners: ["com.example.chat.helper"]),
                .init(id: "com.example.notes", isAllowed: false, owners: [Self.program]),
            ])
    }

    @Test(arguments: [PropertyListSerialization.PropertyListFormat.binary, .xml])
    func changesOnlyTheSwitch(format: PropertyListSerialization.PropertyListFormat) throws {
        var list = try #require(AllowList(data(raw, format)))
        list.set("com.example.chat", isAllowed: false)
        var expected = raw
        var chat = try #require(expected[1] as? [String: Any])
        chat["isAllowed"] = false
        expected[1] = chat
        var written = PropertyListSerialization.PropertyListFormat.openStep
        let result = try PropertyListSerialization.propertyList(from: #require(list.data), format: &written)
        #expect(result as? NSArray == expected as NSArray)
        #expect(written == format)
    }

    @Test func rejectsOtherFormats() throws {
        #expect(AllowList(Data("no list".utf8)) == nil)
        #expect(try AllowList(data(["a": 1])) == nil)
        #expect(try AllowList(data(["only a key"])) == nil)
    }
}
