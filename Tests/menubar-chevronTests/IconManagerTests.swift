import Testing
@testable import menubar_chevron

@MainActor
struct IconManagerTests {
    /// Chat is dragged left of the chevron.
    private func withHiddenChat() -> (FakeMenuBar, IconManager) {
        let bar = FakeMenuBar("<", "Chat", "Notes", "WiFi")
        let icons = bar.launch()
        bar.order["status:Chat::Item-0"] = 450
        icons.sync()
        return (bar, icons)
    }

    @Test func firstLaunchHidesNothing() {
        let bar = FakeMenuBar("<", "Chat", "-Notes", "WiFi")
        let icons = bar.launch()
        #expect(bar.visible == ["<", "Chat", "WiFi"])
        #expect(icons.hiddenCount == 0)
        #expect(icons.place("Notes") == .off)
        #expect(bar.writes == 0)
    }

    @Test func draggingLeftHidesAndTheChevronTogglesIt() {
        let (bar, icons) = withHiddenChat()
        #expect(bar.visible == ["<", "Notes", "WiFi"])
        #expect(icons.place("Chat") == .hidden)
        icons.toggleReveal()
        #expect(bar.visible == ["Chat", "<", "Notes", "WiFi"])
        icons.toggleReveal()
        #expect(bar.visible == ["<", "Notes", "WiFi"])
    }

    @Test func draggingBackKeepsItShown() {
        let (bar, icons) = withHiddenChat()
        icons.toggleReveal()
        bar.order["status:Chat::Item-0"] = 250
        icons.sync()
        icons.toggleReveal()
        #expect(bar.visible == ["<", "Chat", "Notes", "WiFi"])
        #expect(icons.place("Chat") == .shown)
    }

    @Test func draggingTheChevronHidesWhatItPasses() {
        let bar = FakeMenuBar("<", "Chat", "Notes", "WiFi")
        let icons = bar.launch()
        bar.order = [
            FakeMenuBar.chevron: 150, "status:Chat::Item-0": 340, "status:Notes::Item-0": 240, "module:WiFi": 100,
        ]
        icons.sync()
        #expect(bar.visible == ["<", "WiFi"])
        #expect(icons.hiddenCount == 2)
    }

    @Test func offStaysOffWhileHiddenIconsShow() {
        let (bar, icons) = withHiddenChat()
        icons.put("Notes", .off)
        icons.put("Chat", .off)
        icons.toggleReveal()
        #expect(bar.visible == ["<", "WiFi"])
        icons.put("Chat", .hidden)
        #expect(bar.visible == ["Chat", "<", "WiFi"])
    }

    @Test func theListMovesIconsAcrossTheChevron() {
        let bar = FakeMenuBar("Old", "<", "Chat", "Notes", "WiFi")
        let icons = bar.launch()
        icons.put("Notes", .hidden)
        #expect(bar.visible == ["<", "Old", "Chat", "WiFi"])
        icons.toggleReveal()
        #expect(bar.visible == ["Notes", "<", "Old", "Chat", "WiFi"])
        icons.put("Notes", .shown)
        #expect(bar.visible == ["<", "Notes", "Old", "Chat", "WiFi"])
    }

    @Test func turnsOnWhatWasOffInMacOS() {
        let bar = FakeMenuBar("-Sound", "<", "Chat")
        let icons = bar.launch()
        icons.put("Sound", .shown)
        #expect(bar.visible == ["<", "Sound", "Chat"])
        #expect(bar.all[0].value == 18)
        icons.restoreAll()
        #expect(bar.visible == ["<", "Sound", "Chat"])
    }

    @Test func shownKeepsAnIconThatIsOnlyThereWhileInUse() {
        let bar = FakeMenuBar("<", "Sound")
        bar.all[0].isOnlyWhenActive = true
        let icons = bar.launch()
        #expect(bar.all[0].value == 2)
        icons.put("Sound", .shown)
        #expect(bar.all[0].value == 18)
    }

    @Test func aRevealedIconThatIsOnlyThereWhileInUseStaysSo() {
        let bar = FakeMenuBar("<", "Sound")
        bar.all[0].isOnlyWhenActive = true
        let icons = bar.launch()
        icons.put("Sound", .hidden)
        icons.toggleReveal()
        icons.put("Sound", .shown)
        #expect(bar.all[0].value == 2)
    }

    @Test(arguments: [IconManager.Place.hidden, .shown])
    func quittingLeavesOffWhatWasOffInMacOS(first: IconManager.Place) {
        let bar = FakeMenuBar("<", "-Sound", "Chat")
        let icons = bar.launch()
        icons.put("Sound", first)
        icons.put("Sound", .off)
        #expect(icons.place("Sound") == .off)
        icons.restoreAll()
        #expect(bar.visible == ["<", "Chat"])
        #expect(bar.saved.restore.isEmpty)
    }

    /// macOS moves the chevron when icons to its right come or go. Icons that are off keep old positions.
    @Test func iconsKeepTheirOrderWhenTheChevronPassesThem() {
        let bar = FakeMenuBar("<", "Mid", "Alpha", "Zed")
        let icons = bar.launch()
        for id in ["Mid", "Alpha", "Zed"] { icons.put(id, .hidden) }
        icons.toggleReveal()
        let order = bar.visible
        icons.toggleReveal()
        bar.order[FakeMenuBar.chevron] = 5000
        icons.toggleReveal()
        #expect(bar.visible == order)
        // The other way around: the shown ones are left of an old position of the chevron.
        let next = FakeMenuBar("Mid", "Alpha", "Zed", "<")
        _ = next.launch()
        #expect(next.visible == ["<", "Mid", "Alpha", "Zed"])
    }

    @Test func anIconWithoutAPositionGoesToItsSide() {
        let bar = FakeMenuBar("<", "Chat")
        bar.add("Sound", position: nil)
        _ = bar.launch()
        #expect(bar.visible == ["<", "Sound", "Chat"])
    }

    // MARK: Apps

    @Test func aNewAppStartsHidden() {
        let (bar, icons) = withHiddenChat()
        bar.add("New", position: nil)
        icons.sync()
        #expect(icons.place("New") == .hidden)
        #expect(!bar.visible.contains("New"))
        icons.put("New", .shown)
        #expect(bar.visible == ["<", "New", "Notes", "WiFi"])
    }

    @Test func allIconsOfAnAppStayTogether() {
        let bar = FakeMenuBar("<", "Chat", "Stats", "WiFi")
        bar.all[1].positionNames.append("status:Stats::cpu")
        bar.order["status:Stats::cpu"] = 180
        let icons = bar.launch()
        bar.order["status:Stats::cpu"] = 450
        icons.sync()
        #expect(bar.visible == ["<", "Chat", "WiFi"])
        icons.toggleReveal()
        #expect(bar.visible == ["Stats", "Stats", "<", "Chat", "WiFi"])
    }

    @Test func aSecondIconJoinsTheFirst() {
        let bar = FakeMenuBar("<", "Chat", "WiFi")
        let icons = bar.launch()
        bar.all[0].positionNames.append("status:Chat::second")
        bar.order["status:Chat::second"] = 900
        icons.sync()
        #expect(bar.visible == ["<", "Chat", "Chat", "WiFi"])
    }

    @Test func aNewAppCanBeDraggedOut() {
        let (bar, icons) = withHiddenChat()
        bar.add("New", position: nil)
        icons.sync()
        icons.toggleReveal()
        bar.order["status:New::Item-0"] = 250
        icons.sync()
        #expect(icons.place("New") == .shown)
    }

    /// macOS keeps old positions for icons that aren't in the menu bar.
    @Test func anOldPositionHidesNothing() {
        let bar = FakeMenuBar("<", "Chat", "Closed", "WiFi")
        let icons = bar.launch()
        bar.order[FakeMenuBar.chevron] = 150
        bar.order["status:Chat::Item-0"] = 140
        icons.sync()
        #expect(icons.place("Closed") == .shown)
        #expect(bar.visible.first == "<")
    }

    @Test func givesUpOnAMoveThatMacOSDoesNotKeep() {
        let (bar, icons) = withHiddenChat()
        bar.ignoresMoves = true
        bar.order["status:Chat::Item-0"] = 100
        bar.moves = 0
        for _ in 1...5 { icons.sync() }
        #expect(bar.moves == 1)
        bar.ignoresMoves = false
        icons.toggleReveal()
        #expect(bar.visible == ["Chat", "<", "Notes", "WiFi"])
    }

    // MARK: Quit, crash and System Settings

    @Test func quittingPutsEverythingBackAndTheNextLaunchHidesItAgain() {
        let (bar, icons) = withHiddenChat()
        icons.put("WiFi", .off)
        icons.restoreAll()
        #expect(bar.visible == ["Chat", "<", "Notes", "WiFi"])
        #expect(bar.all.first { $0.id == "WiFi" }?.value == 2)
        #expect(bar.saved.restore.isEmpty)
        let next = bar.launch(bar.saved)
        #expect(bar.visible == ["<", "Notes"])
        #expect(next.place("Chat") == .hidden)
        #expect(next.place("WiFi") == .off)
    }

    @Test func aLaunchAfterACrashStillKnowsWhatToPutBack() {
        let (bar, icons) = withHiddenChat()
        icons.put("WiFi", .off)
        let next = bar.launch(bar.saved)
        #expect(next.place("Chat") == .hidden)
        next.restoreAll()
        #expect(bar.visible == ["Chat", "<", "Notes", "WiFi"])
        #expect(bar.all.first { $0.id == "WiFi" }?.value == 2)
    }

    @Test func aFailedWriteIsTriedAgain() {
        let (bar, icons) = withHiddenChat()
        bar.fails = true
        icons.toggleReveal()
        #expect(!bar.visible.contains("Chat"))
        bar.fails = false
        icons.sync()
        #expect(bar.visible.contains("Chat"))
    }

    @Test(arguments: [true, false])
    func onlyTheUserTurnsAnIconBackOn(inSettings: Bool) {
        let (bar, icons) = withHiddenChat()
        icons.put("Notes", .off)
        bar.isSettingsOpen = inSettings
        bar.all[1].isOn = true
        icons.sync()
        #expect(icons.place("Notes") == (inSettings ? .shown : .off))
        #expect(bar.visible.contains("Notes") == inSettings)
    }

    /// macOS puts it left of the chevron if its old position is there.
    @Test func anIconTurnedOnInSystemSettingsStaysOn() {
        let bar = FakeMenuBar("<", "Chat", "Notes")
        let icons = bar.launch()
        bar.all[0].isOn = false
        icons.sync()
        bar.all[0].isOn = true
        bar.order = [FakeMenuBar.chevron: 150, "status:Chat::Item-0": 180, "status:Notes::Item-0": 100]
        icons.sync()
        #expect(bar.visible == ["<", "Chat", "Notes"])
    }

    @Test func choosingOffAgainChangesNothing() {
        let bar = FakeMenuBar("<", "-Chat")
        let icons = bar.launch()
        icons.put("Chat", .off)
        bar.isSettingsOpen = true
        bar.all[0].isOn = true
        icons.sync()
        #expect(icons.place("Chat") == .shown)
    }

    @Test func waitsUntilTheChevronHasAPosition() {
        let bar = FakeMenuBar("<", "Chat")
        bar.order[FakeMenuBar.chevron] = nil
        let icons = bar.launch()
        #expect(bar.saved == .init())
        #expect(icons.items.count == 1)
    }
}
