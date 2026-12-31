import Testing
@testable import menubar_chevron

struct PositionsTests {
    @Test func findsTheIconsOfAnApp() {
        let entries = [
            AllowList.Entry(id: "com.example.chat", isAllowed: true, owners: ["com.example.chat.helper"]),
            AllowList.Entry(id: "com.example.notes", isAllowed: true, owners: ["file:///Apps/Notes%20Bar.app/notes-bar"]),
            // Started from a terminal, a second copy is listed under the terminal.
            AllowList.Entry(id: "com.example.terminal", isAllowed: true, owners: ["file:///tmp/notes-bar"]),
            AllowList.Entry(id: "com.example.closed", isAllowed: true, owners: ["com.example.closed"]),
        ]
        let all = [
            "status:com.example.chat.helper::a", "status:com.example.chat::b", "status:notes-bar::Item-0",
            "status:com.example.chatter::Item-0", "module:WiFi",
        ]
        #expect(
            Positions.names(of: entries, in: all) == [
                "com.example.chat": ["status:com.example.chat.helper::a", "status:com.example.chat::b"],
                "com.example.notes": ["status:notes-bar::Item-0"],
                "com.example.terminal": [],
                "com.example.closed": ["status:com.example.closed::Item-0"],
            ])
    }

    @Test(arguments: [true, false])
    func placesNextToTheChevronInOrder(left: Bool) throws {
        var positions = try #require(Positions(["<": 100, "a": 140, "b": 60, "c": 90, "d": 30], chevron: "<"))
        let placed = positions.place(["b", "c"], left: left)
        #expect(placed["b"]! < placed["c"]!)
        #expect(placed.values.allSatisfy { left ? $0 > 100 && $0 < 140 : $0 < 100 && $0 > 30 })
    }
}
