//
//  AppTests.swift
//  AppTests
//
//  Created by John Hanna on 3/6/26.
//

import XCTest
@testable import App

// Integration tests — hit the live worker API.
// Run with Cmd+U in Xcode (or Product > Test).
// The comprehensive test is skipped by default; remove the throw to enable it.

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
