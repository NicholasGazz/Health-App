import Foundation
import Testing
@testable import HealthCore

@Suite struct TabTests {
    @Test func startsWithTheApprovedTabs() {
        let doc = UserDocument()
        #expect(doc.pinned.map(\.name) == ["Today", "Sleep", "Heart"])
        #expect(doc.unpinned.map(\.name) == ["Weight", "Fitness", "Recovery"])
        #expect(doc.showsHealthAgeTab && doc.pinnedCount == 4)
        let heart = doc.pinned[2]
        #expect(Card.rows(heart.cards)[1].map(\.content) == [.metric(Metric.allDayHRV.id), .metric(Metric.overnightHRV.id)])
        for tab in doc.tabs { for card in tab.cards { #expect(card.isKnown(in: doc), "\(card)") } }
    }

    @Test func healthAgeCanBeHiddenOrReplacedWithoutLosingWeight() throws {
        var doc = UserDocument()
        let weight = doc.unpinned[0]
        doc.settings.healthAge = false
        #expect(!doc.showsHealthAgeTab && doc.pinnedCount == 3)
        doc.settings.healthAge = true
        #expect(doc.showsHealthAgeTab)
        doc.setHealthAgePinned(false)
        #expect(doc.pin(weight.id) == true)
        doc.setHealthAgePinned(true)
        #expect(!doc.showsHealthAgeTab && doc.pinnedCount == 4)
        doc.unpin(weight.id)
        let saved = try JSONDecoder().decode(UserDocument.self, from: JSONEncoder().encode(doc))
        #expect(!saved.showsHealthAgeTab && saved.tab(weight.id) == weight)
        doc.setHealthAgePinned(true)
        #expect(doc.showsHealthAgeTab)
    }

    @Test func upgradePreservesExistingCardsAndCustomPins() throws {
        struct OldLayout: Encodable {
            var tabs = UserDocument().tabs
            var pinnedIDs: [UUID] = []
            var settings = AppSettings()
            func upgrade() throws -> UserDocument {
                try JSONDecoder().decode(UserDocument.self, from: JSONEncoder().encode(self))
            }
        }
        var old = OldLayout()
        old.tabs[2].cards.removeAll { $0.content == .metric(Metric.allDayHRV.id) }
        for i in old.tabs[2].cards.indices where old.tabs[2].cards[i].content == .heartNotices {
            old.tabs[2].cards[i].size = .half
        }
        old.pinnedIDs = old.tabs.prefix(4).map(\.id)
        let updated = try old.upgrade()
        #expect(updated.showsHealthAgeTab && updated.pinnedIDs == Array(old.pinnedIDs.prefix(3)))
        #expect(updated.unpinned.first == old.tabs[3])
        #expect(updated.tabs[2].cards[1].content == .metric(Metric.allDayHRV.id))
        #expect(updated.tabs[2].cards[2] == old.tabs[2].cards[1])
        #expect(try JSONDecoder().decode(UserDocument.self, from: JSONEncoder().encode(updated)) == updated)
        old.settings.defaultTab = old.tabs[3].id
        #expect(try old.upgrade().pinnedIDs == old.pinnedIDs)
        old.settings.defaultTab = nil
        old.pinnedIDs.swapAt(0, 1)
        #expect(try old.upgrade().pinnedIDs == old.pinnedIDs)
        old.tabs[2].cards[1].tint = .amber
        let custom = try old.upgrade()
        #expect(custom.tabs == old.tabs && !custom.showsHealthAgeTab)
    }

    @Test func onlyFourTabsCanBePinned() {
        var doc = UserDocument()
        let fitness = doc.unpinned[1].id
        #expect(doc.pin(fitness) == false && doc.pinnedCount == 4)
        doc.unpin(doc.pinned[1].id)
        #expect(doc.pin(fitness) == true)
        #expect(doc.pinned.map(\.name) == ["Today", "Heart", "Fitness"])
    }

    @Test func tabsCanBeMadeCopiedMovedAndDeleted() {
        var doc = UserDocument()
        let id = doc.addTab(name: "Wind down", symbol: "moon", colour: .violet, cards: [Card(.metric(Metric.bedtime.id))])
        #expect(doc.unpinned.last?.id == id)
        let copy = doc.duplicate(id)!
        #expect(doc.tab(copy)?.name == "Wind down copy" && doc.tab(copy)?.cards.map(\.content) == [.metric(Metric.bedtime.id)])
        #expect(doc.tab(copy)?.cards[0].id != doc.tab(id)?.cards[0].id)
        doc.movePinned(from: 0, to: 2)
        #expect(doc.pinned.map(\.name) == ["Sleep", "Heart", "Today"])
        doc.delete(id)
        #expect(doc.tab(id) == nil && doc.tabs.count == 7)
    }

    @Test func cardsCanBeAddedMovedAndRemoved() {
        var doc = UserDocument()
        let today = doc.pinned[0].id
        doc.edit(today) { $0.cards = [Card(.metric("a")), Card(.metric("b")), Card(.metric("c"))] }
        doc.moveCard(in: today, from: 0, to: 2)
        #expect(doc.tab(today)!.cards.map(\.content) == [.metric("b"), .metric("c"), .metric("a")])
    }

    @Test func turningAScoreOffHidesItsCardsWithoutForgettingThem() {
        var doc = UserDocument()
        let recovery = doc.unpinned[2]
        #expect(doc.visibleCards(recovery).contains { $0.content == .score(.readiness) })
        doc.settings.readiness = false
        #expect(!doc.visibleCards(recovery).contains { $0.content == .score(.readiness) })
        doc.settings.readiness = true
        #expect(doc.visibleCards(recovery).map(\.id) == recovery.cards.map(\.id))
    }
}

@Suite struct UndoTests {
    @Test func everyChangeCanBeUndoneAndRedone() {
        var history = History(UserDocument())
        history.change("Rename tab") { $0.tabs[0].name = "Mine" }
        history.change("Pin") { $0.unpin($0.pinned[2].id) }
        #expect(history.undoName == "Pin")
        history.undo(); history.undo()
        #expect(history.now.tabs[0].name == "Today" && !history.canUndo)
        history.redo()
        #expect(history.now.tabs[0].name == "Mine" && history.redoName == "Pin")
        history.change("Accent") { $0.settings.accent = .coral }
        #expect(!history.canRedo)
    }

    @Test func aChangeThatDoesNothingIsNotRecorded() {
        var history = History(UserDocument())
        history.change("Nothing") { _ in }
        #expect(!history.canUndo)
    }

    @Test func keepsTheLastFifty() {
        var history = History(UserDocument())
        for i in 0..<80 { history.change("\(i)") { $0.tabs[0].name = "\(i)" } }
        var count = 0
        while history.canUndo { history.undo(); count += 1 }
        #expect(count == 50)
    }
}

@Suite struct BackupTests {
    @Test func aBackupRestoresEverything() throws {
        var doc = UserDocument()
        doc.notes.append(Note(from: Day(2026, 5, 1), to: Day(2026, 5, 2), text: "Made up", tags: ["Travel"], shownOn: nil))
        doc.styles[Metric.weight.id] = MetricStyle(name: "Mass", unit: "lb", goal: Goal(75, .atMost))
        doc.custom.append(CustomMetric(name: "Energy per 100 steps", unit: "kcal", kind: .formula([.metric(Metric.activeEnergy.id), .divide, .metric(Metric.steps.id), .times, .number(100)])))
        let correction = Correction(reading: UUID(), metric: Metric.weight.id, change: .replace(78.2), reason: "Typing mistake", madeOn: Date(timeIntervalSince1970: 1e9))
        let typed = Reading(metric: "x", value: 3, start: Date(timeIntervalSince1970: 1e9), end: Date(timeIntervalSince1970: 1e9), source: .typedHere)
        let back = try Backup.read(Backup(document: doc, corrections: [correction], readings: [typed], madeOn: Date(timeIntervalSince1970: 2e9)).data())
        #expect(back.document == doc && back.corrections == [correction] && back.readings == [typed])
    }

    @Test func refusesFilesItCannotRead() {
        #expect(throws: Backup.Problem.notABackup) { try Backup.read(Data("hello".utf8)) }
        #expect(throws: Backup.Problem.tooNew) { try Backup.read(Data(#"{"format":99}"#.utf8)) }
    }

    @Test func missingSettingsFallBackToDefaults() throws {
        let doc = try JSONDecoder().decode(UserDocument.self, from: Data(#"{"settings":{"accent":"coral"}}"#.utf8))
        #expect(doc.settings.accent == .coral && doc.settings.readiness && doc.pinnedCount == 4)
    }
}

@Suite struct FormulaTests {
    private func value(_ tokens: [FormulaToken], _ metrics: [MetricID: Double] = [:]) -> Double? { Formula(tokens)?.value { metrics[$0] } }

    @Test func followsTheOrderOfOperations() {
        #expect(value([.number(2), .plus, .number(3), .times, .number(4)]) == 14)
        #expect(value([.open, .number(2), .plus, .number(3), .close, .times, .number(4)]) == 20)
        #expect(value([.number(20), .minus, .number(5), .minus, .number(3)]) == 12)
        #expect(value([.number(100), .divide, .number(5), .divide, .number(2)]) == 10)
        #expect(value([.minus, .number(3), .plus, .number(5)]) == 2)
    }

    @Test func aMissingMetricOrDividingByZeroGivesNoAnswer() {
        #expect(value([.metric("a"), .plus, .number(1)]) == nil)
        #expect(value([.metric("a"), .divide, .metric("b")], ["a": 1, "b": 0]) == nil)
    }

    @Test(arguments: [[], [.plus], [.number(1), .number(2)], [.open, .number(1)], [.number(1), .close], [.number(1), .times], [.open, .close]] as [[FormulaToken]])
    func refusesUnfinishedFormulas(_ tokens: [FormulaToken]) { #expect(Formula(tokens) == nil) }

    @Test func worksOutEachDayThatHasEverything() {
        let d = Day(2026, 5, 1), f = Formula([.metric("a"), .divide, .metric("b"), .times, .number(100)])!
        let s = f.series(for: "c", ["a": DailySeries(first: d, values: [500, nil, 300]), "b": DailySeries(first: d + 1, values: [10, 6000])])
        #expect(s.map(\.day) == [d + 2] && s.first?.value == 5 && s.first?.metric == "c")
        #expect(f.metrics == ["a", "b"])
    }
}

@Suite struct GoalTests {
    @Test func progressTowardsEachKindOfGoal() {
        #expect(Goal(7000, .atLeast).progress(5250) == 0.75 && Goal(7000, .atLeast).progress(9000) == 1)
        #expect(Goal(7000, .atLeast).isMet(7000) && !Goal(7000, .atLeast).isMet(6999))
        #expect(Goal(400, .atMost).isMet(300) && !Goal(400, .atMost).isMet(401) && Goal(400, .atMost).progress(200) == 0.5)
    }
}

@Suite struct NoteTests {
    @Test func notesShowOnTheMetricsYouChose() {
        let d = Day(2026, 5, 1), trip = Note(from: d, to: d + 2, text: "Trip", tags: [], shownOn: [Metric.sleep.id])
        #expect(trip.shows(on: Metric.sleep.id, in: (d + 2)...(d + 9)) && !trip.shows(on: Metric.sleep.id, in: (d + 3)...(d + 9)))
        #expect(!trip.shows(on: Metric.weight.id, in: d...d))
        #expect(Note(from: d, to: d, text: "", tags: ["Illness"], shownOn: nil).shows(on: Metric.weight.id, in: d...d))
    }
}
