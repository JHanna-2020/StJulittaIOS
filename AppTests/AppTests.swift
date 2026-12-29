//
//  AppTests.swift
//  AppTests
//
//  Created by John Hanna on 3/6/26.
//

import XCTest
import UserNotifications
@testable import App

// Integration tests — hit the live worker API.
// Run with Cmd+U in Xcode (or Product > Test).
// The comprehensive test is skipped by default; remove the throw to enable it.

// Fast, offline checks for bugs that have been fixed before.
@MainActor
final class RegressionTests: XCTestCase {

    // Turning reminders off and on used to move untouched reminders to midnight.
    func testReminderDefaultTimes() {
        XCTAssertEqual(ReminderScheduler.configs.map(\.defaultTime), [7, 12, 18, 20].map { $0 * 3600 })
    }

    func testRepairKeepsConfessionReminders() {
        XCTAssertEqual(
            ReminderScheduler.idsToClear(["eveningPrayer_3", "oldBibleReading", "confessionReminder", "confessionReminder_abc"]),
            ["eveningPrayer_3", "oldBibleReading"])
    }

    // Needs notifications allowed for the app on the simulator; skipped otherwise.
    // Midnight reminders left by older versions used to keep firing next to the real ones.
    func testRepairRemovesLeftoverMidnightReminders() async throws {
        let center = UNUserNotificationCenter.current()
        guard try await center.requestAuthorization(options: [.alert, .provisional]) else {
            throw XCTSkip("Notifications are not allowed on this simulator")
        }
        let ud = UserDefaults.standard
        let keys = ReminderScheduler.configs.flatMap { [$0.enabledKey, $0.timeKey, $0.daysKey] } + ["reminderNotificationsEnabled"]
        let saved = keys.map { ($0, ud.object(forKey: $0)) }
        defer {
            for (key, value) in saved { ud.set(value, forKey: key) }
            ReminderScheduler.rescheduleAll()
            center.removePendingNotificationRequests(withIdentifiers: ["confessionReminder_test"])
        }
        keys.forEach(ud.removeObject)
        ud.set(true, forKey: "reminderEveningPrayerEnabled")
        ud.set(true, forKey: "reminderBibleReadingEnabled")

        // One under a current ID, one under an ID the app no longer knows, and one that must survive.
        for id in ["eveningPrayer_3", "oldBibleReading", "confessionReminder_test"] {
            let content = UNMutableNotificationContent()
            content.title = id
            let midnight = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 0, minute: 0), repeats: true)
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: midnight))
        }

        await ReminderScheduler.repair()

        let pending = await center.pendingNotificationRequests()
        let hours = Dictionary(uniqueKeysWithValues: pending.map {
            ($0.identifier, ($0.trigger as? UNCalendarNotificationTrigger)?.dateComponents.hour)
        })
        XCTAssertNotNil(hours["confessionReminder_test"])
        let reminders = hours.filter { $0.key != "confessionReminder_test" }
        XCTAssertEqual(reminders.count, 14)
        for (id, hour) in reminders { XCTAssertEqual(hour, id.hasPrefix("eveningPrayer") ? 18 : 20, id) }
    }

    // Opening the admin page on the schedule's own weekday used to duplicate the last day's slots.
    func testRecurringSlotsAreNotDuplicated() throws {
        let cal = churchCalendar
        let schedule = RecurringSchedule(id: "s", dayOfWeek: 7, startHour: 17, startMinute: 0, endHour: 18, endMinute: 0)
        let saturday = try XCTUnwrap(cal.date(from: DateComponents(year: 2027, month: 1, day: 9, hour: 9)))
        var slots: [Date] = []
        for minutes in [0, 5, 10] {
            let now = saturday.addingTimeInterval(Double(minutes) * 60)
            let end = try XCTUnwrap(cal.date(byAdding: .weekOfYear, value: 4, to: now))
            // Same range the app asks Firestore for.
            let existing = slots.filter { $0 >= now && $0 <= end }
            slots += RecurringSchedule.missingSlots(for: [schedule], existing: existing, from: now, through: end)
        }
        XCTAssertEqual(slots.count, 16)
        XCTAssertEqual(Set(slots).count, 16)
    }

    // An admin travelling abroad used to add a second set of slots at the wrong hours.
    func testRecurringSlotsUseChurchTime() throws {
        let phoneZone = NSTimeZone.default
        defer { NSTimeZone.default = phoneZone }
        NSTimeZone.default = try XCTUnwrap(TimeZone(identifier: "Africa/Cairo"))
        let schedule = RecurringSchedule(id: "s", dayOfWeek: 7, startHour: 17, startMinute: 0, endHour: 17, endMinute: 15)
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2027-01-04T15:00:00Z"))
        let slots = RecurringSchedule.missingSlots(for: [schedule], existing: [], from: now, through: now.addingTimeInterval(7 * 86400))
        XCTAssertEqual(slots, [ISO8601DateFormatter().date(from: "2027-01-09T23:00:00Z")]) // 5 PM in Houston
    }

    // Adding a single day covers only that day, and skips times that already exist.
    func testOneDaySlotsSkipExistingTimes() throws {
        let day = try XCTUnwrap(churchCalendar.date(from: DateComponents(year: 2027, month: 1, day: 9)))
        let schedule = RecurringSchedule(id: "", dayOfWeek: 7, startHour: 17, startMinute: 0, endHour: 18, endMinute: 0)
        let first = day.addingTimeInterval(17 * 3600)
        let slots = RecurringSchedule.missingSlots(for: [schedule], existing: [first], from: day, through: day.addingTimeInterval(86400))
        XCTAssertEqual(slots, [15, 30, 45].map { first.addingTimeInterval($0 * 60) })
    }

    // MARK: Notes

    private func temporaryNotesFile() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder.appendingPathComponent("notes.json")
    }

    func testNotesAreSavedAndReloaded() throws {
        let file = try temporaryNotesFile()
        let store = NotesStore(fileURL: file)
        XCTAssertTrue(store.add(title: "One", body: ""))
        XCTAssertTrue(store.add(title: "Two", body: ""))
        var one = store.notes[1]
        one.body = "changed"
        XCTAssertTrue(store.update(one))
        XCTAssertEqual(NotesStore(fileURL: file).notes.map(\.title), ["One", "Two"])
        XCTAssertTrue(store.delete(store.notes[0]))
        XCTAssertEqual(NotesStore(fileURL: file).notes.map(\.title), ["Two"])
    }

    func testUnreadableNotesAreNotOverwritten() throws {
        // A folder in the file's place can't be read, like a locked file.
        let file = try temporaryNotesFile()
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        let store = NotesStore(fileURL: file)
        XCTAssertTrue(store.loadFailed)
        XCTAssertFalse(store.add(title: "New", body: ""))
        XCTAssertTrue(store.notes.isEmpty)
    }

    func testDamagedNotesAreKeptAside() throws {
        let file = try temporaryNotesFile()
        try Data("damaged".utf8).write(to: file)
        let store = NotesStore(fileURL: file)
        XCTAssertTrue(store.add(title: "New", body: ""))
        let names = try FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path)
        let copy = try XCTUnwrap(names.first { $0.contains("damaged") })
        XCTAssertEqual(try Data(contentsOf: file.deletingLastPathComponent().appendingPathComponent(copy)), Data("damaged".utf8))
    }

    func testUpdateVersionComparison() {
        XCTAssertTrue(AppUpdateChecker.isUpdateAvailable(current: "1.9", latest: "1.10"))
        XCTAssertFalse(AppUpdateChecker.isUpdateAvailable(current: "1.8", latest: "1.8"))
    }

    func testDriveResponseReadsNextPageToken() throws {
        let json = Data(#"{"nextPageToken":"abc","files":[{"id":"1","name":"a.mp3","mimeType":"audio/mpeg"}]}"#.utf8)
        XCTAssertEqual(try JSONDecoder().decode(DriveResponse.self, from: json).nextPageToken, "abc")
    }

    func testPlaylistsHaveBuiltInPictures() {
        for playlist in PlaylistLibrary.sermonPlaylists + [YouTubePlaylist(title: "Sermons", playlistId: "x")] {
            XCTAssertNotNil(playlist.bundledImageName, playlist.title)
        }
        XCTAssertNil(YouTubePlaylist(title: "Something new", playlistId: "x").bundledImageName)
    }

    func testNewsletterNamesAreTidied() {
        let expected = [
            "Newsletter_12._27.26.pdf": "Newsletter_12.27.26",
            "Newsletter_12.6.26.pdf": "Newsletter_12.06.26",
            "Newsletter_11-8-26.pdf": "Newsletter_11.08.26",
            "Newsletter_11_1_2026.pdf": "Newsletter_11.01.26",
            "Newsletter_11.22.26.pdf": "Newsletter_11.22.26",
            // Left as they are: extra words, another kind of file, no date.
            "Newsletter_11.22.26 Arabic.pdf": "Newsletter_11.22.26 Arabic",
            "Flyer_11.22.26.pdf": "Flyer_11.22.26",
            "Newsletter.pdf": "Newsletter",
        ]
        for (name, shown) in expected {
            let file = DriveFile(id: "1", name: name, mimeType: "application/pdf")
            XCTAssertEqual(DriveService.withTidyNewsletterName(file).nameWithoutExtension, shown)
        }
    }

    func testNewslettersSortNewestFirst() {
        let files = ["Newsletter_1_4_26.pdf", "Newsletter_11.15.2026.pdf", "Undated.pdf"]
            .map { DriveFile(id: $0, name: $0, mimeType: "application/pdf") }
        XCTAssertEqual(DriveService.sortedNewestFirst(files).map(\.name),
                       ["Newsletter_11.15.2026.pdf", "Newsletter_1_4_26.pdf", "Undated.pdf"])
    }
}

@MainActor
final class DiocesanQATests: XCTestCase {

    // MARK: - Categories

    func testCategoriesLoad() async throws {
        let service = QAService()
        await service.fetchCategories()
        XCTAssertFalse(service.categories.isEmpty, "No categories returned from worker")
        for cat in service.categories {
            XCTAssertFalse(cat.id.isEmpty,   "Category has empty id: \(cat.name)")
            XCTAssertFalse(cat.name.isEmpty, "Category has empty name")
            XCTAssertGreaterThanOrEqual(cat.count, 0, "Category '\(cat.name)' has negative count")
        }
    }

    // MARK: - Question List

    // "Abortion" (catid=711) declares 4 questions — small and stable.
    func testKnownCategoryReturnsAllQuestions() async throws {
        let service = QAService()
        let questions = await service.loadQuestions(catid: "711")
        XCTAssertEqual(questions.count, 4,
                       "Abortion category: expected 4 questions, got \(questions.count)")
        XCTAssertTrue(questions.allSatisfy { !$0.id.isEmpty && !$0.title.isEmpty },
                      "Some questions have empty id or title")
    }

    // qid=110 (Agpeya category) has <em> inside its title.
    // Before the fix, this question was silently dropped entirely.
    func testQuestionTitleWithInlineHTMLIsStripped() async throws {
        let service = QAService()
        let questions = await service.loadQuestions(catid: "419")
        let q = questions.first { $0.id == "110" }
        XCTAssertNotNil(q, "Question 110 not found — titles with <em> tags may still be dropped")
        XCTAssertFalse(q?.title.contains("<") ?? false,
                       "Title still contains raw HTML: \(q?.title ?? "")")
        XCTAssertFalse(q?.title.isEmpty ?? true, "Title is empty after stripping")
    }

    // MARK: - Question Detail

    // qid=2164: "Are abortions permitted by the Church for any reason?"
    func testQuestionDetailHasQuestionAndAnswers() async throws {
        let service = QAService()
        let detail = await service.fetchDetail(qid: "2164")
        XCTAssertNotNil(detail, "fetchDetail returned nil for qid 2164")
        guard let d = detail else { return }
        XCTAssertFalse(d.question.isEmpty, "Question text is empty")
        XCTAssertFalse(d.answers.isEmpty,  "No answer paragraphs returned")
        XCTAssertTrue(d.answers.allSatisfy { !$0.isEmpty }, "An answer paragraph is empty")
    }

    // qid=2164 has two paragraphs: the ruling, then a Psalm quote.
    // Catches the bug where <p> tag stripping merges paragraphs together.
    func testQuestionDetailIncludesAllParagraphs() async throws {
        let service = QAService()
        let detail = await service.fetchDetail(qid: "2164")
        XCTAssertNotNil(detail, "fetchDetail returned nil")
        let fullText = detail?.answers.joined(separator: " ") ?? ""
        XCTAssertTrue(fullText.contains("precious"),
                      "First paragraph missing from answer")
        XCTAssertTrue(fullText.contains("Psalm"),
                      "Scripture paragraph missing — multi-paragraph parsing may be broken")
    }

    // MARK: - Search

    func testSearchReturnsResults() async throws {
        let service = QAService()
        await service.search(query: "baptism")
        XCTAssertFalse(service.searchResults.isEmpty,
                       "Search for 'baptism' returned no results")
        XCTAssertTrue(service.searchResults.allSatisfy { !$0.id.isEmpty && !$0.title.isEmpty },
                      "Some search results have empty id or title")
    }

    // MARK: - Comprehensive (slow — skipped by default)

    // For every category, checks that the fetched question count matches the
    // count shown on the category card. Any mismatch = questions being dropped.
    // To run: remove the `throw XCTSkip(...)` line below.
    func testAllCategoryQuestionCountsMatch() async throws {
        throw XCTSkip("Slow test (~2-3 min) — remove this line to run")

        let service = QAService()
        await service.fetchCategories()
        XCTAssertFalse(service.categories.isEmpty)

        var mismatches: [String] = []
        for cat in service.categories {
            let questions = await service.loadQuestions(catid: cat.id)
            if questions.count != cat.count {
                mismatches.append("\(cat.name): card says \(cat.count), fetched \(questions.count)")
            }
        }

        XCTAssertTrue(mismatches.isEmpty,
                      "Question count mismatches:\n" + mismatches.sorted().joined(separator: "\n"))
    }
}

// Offline checks for the audio player's skip buttons.
@MainActor
final class AudioPlayerSkipTests: XCTestCase {

    // Skipping before the track length had loaded used to jump back to 0:01.
    func testSkipBeforeDurationLoads() {
        let vm = AudioPlayerViewModel()
        vm.currentTime = 600
        vm.seek(by: 15)
        XCTAssertEqual(vm.currentTime, 615)
    }

    func testSkipStaysInsideTrack() {
        let vm = AudioPlayerViewModel()
        vm.duration = 100
        vm.currentTime = 95
        vm.seek(by: 15)
        XCTAssertEqual(vm.currentTime, 100)
        vm.currentTime = 5
        vm.seek(by: -15)
        XCTAssertEqual(vm.currentTime, 0)
    }
}
