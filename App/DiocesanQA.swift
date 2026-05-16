import SwiftUI
import Combine

// MARK: - Models

struct QACategory: Identifiable, Codable {
    let id: String
    let name: String
    let count: Int
}

struct QAListItem: Identifiable, Decodable {
    let id: String
    let title: String
}

struct QADetail: Identifiable, Decodable {
    let id: String
    let question: String
    let answers: [String]
}

// MARK: - Service

private let qaWorkerURL = URL(string: "https://api.media-d35.workers.dev")!

@MainActor
final class QAService: ObservableObject {
    @Published var categories: [QACategory] = []
    @Published var searchResults: [QAListItem] = []
    @Published var isLoadingCategories = false
    @Published var isSearching = false

    private let cacheKey = "qaCategories_v1"
    private let cacheDateKey = "qaCategories_v1_date"

    func fetchCategories() async {
        // Show cached categories immediately — no spinner on repeat visits
        if categories.isEmpty, let cached = loadCachedCategories() {
            categories = cached
        }

        // Only hit the network if cache is older than 12 hours or empty
        let lastFetch = UserDefaults.standard.object(forKey: cacheDateKey) as? Date ?? .distantPast
        guard categories.isEmpty || Date().timeIntervalSince(lastFetch) > 12 * 3600 else { return }

        isLoadingCategories = categories.isEmpty // only show spinner on first-ever load
        defer { isLoadingCategories = false }
        do {
            let data = try await post(["service": "dioceseQACategories"])
            let fresh = try JSONDecoder().decode([QACategory].self, from: data)
            categories = fresh
            UserDefaults.standard.set(try? JSONEncoder().encode(fresh), forKey: cacheKey)
            UserDefaults.standard.set(Date(), forKey: cacheDateKey)
        } catch {}
    }

    private func loadCachedCategories() -> [QACategory]? {
        guard let data = UserDefaults.standard.data(forKey: cacheKey) else { return nil }
        return try? JSONDecoder().decode([QACategory].self, from: data)
    }

    func loadQuestions(catid: String) async -> [QAListItem] {
        do {
            let data = try await post(["service": "dioceseQAList", "catid": catid])
            return (try? JSONDecoder().decode([QAListItem].self, from: data)) ?? []
        } catch {
            return []
        }
    }

    func search(query: String) async {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isSearching = true
        defer { isSearching = false }
        do {
            let data = try await post(["service": "dioceseQAList", "query": query])
            searchResults = (try? JSONDecoder().decode([QAListItem].self, from: data)) ?? []
        } catch {
            searchResults = []
        }
    }

    func fetchDetail(qid: String) async -> QADetail? {
        do {
            let data = try await post(["service": "dioceseQADetail", "qid": qid])
            return try JSONDecoder().decode(QADetail.self, from: data)
        } catch {
            return nil
        }
    }

    private func post(_ payload: [String: Any]) async throws -> Data {
        var req = URLRequest(url: qaWorkerURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, _) = try await URLSession.shared.data(for: req)
        return data
    }
}

// MARK: - Main View

struct DiocesanQAView: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16
    @StateObject private var service = QAService()
    @State private var searchText = ""
    @State private var searchSubmitted = false
    @State private var selectedSearchItem: QAListItem?

    var body: some View {
        NavigationStack {
            Group {
                if searchSubmitted && !searchText.isEmpty {
                    searchResultsList
                } else {
                    categoryGrid
                }
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Diocese Q&A")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, prompt: "Search all questions")
            .onSubmit(of: .search) {
                searchSubmitted = true
                Task { await service.search(query: searchText) }
            }
            .onChange(of: searchText) { newValue in
                if newValue.isEmpty {
                    searchSubmitted = false
                    service.searchResults = []
                }
            }
            .sheet(item: $selectedSearchItem) { item in
                QADetailSheet(item: item, service: service, fontSize: appFontSize)
            }
            .task { await service.fetchCategories() }
        }
    }

    @ViewBuilder
    private var categoryGrid: some View {
        if service.isLoadingCategories {
            VStack(spacing: 16) {
                ProgressView()
                Text("Loading topics…")
                    .font(.system(size: appFontSize - 2))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if service.categories.isEmpty {
            emptyState(message: "No topics available.")
        } else {
            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 155), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(service.categories) { cat in
                        NavigationLink {
                            QACategoryView(
                                category: cat,
                                service: service,
                                fontSize: appFontSize
                            )
                        } label: {
                            QACategoryCard(category: cat, fontSize: appFontSize)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
    }

    @ViewBuilder
    private var searchResultsList: some View {
        if service.isSearching {
            VStack(spacing: 16) {
                ProgressView()
                Text("Searching…")
                    .font(.system(size: appFontSize - 2))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if service.searchResults.isEmpty {
            emptyState(message: "No results for \"\(searchText)\".")
        } else {
            List(service.searchResults) { item in
                Button { selectedSearchItem = item } label: {
                    HStack {
                        Text(item.title)
                            .font(.system(size: appFontSize - 1))
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(Color(.tertiaryLabel))
                    }
                    .padding(.vertical, 2)
                }
            }
            .listStyle(.insetGrouped)
        }
    }

    private func emptyState(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            Text(message)
                .font(.system(size: appFontSize - 1))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

// MARK: - Category Card

private struct QACategoryCard: View {
    let category: QACategory
    let fontSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.purple.opacity(0.13))
                        .frame(width: 38, height: 38)
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: fontSize - 1))
                        .foregroundColor(.purple)
                }
                Spacer()
                Text("\(category.count)")
                    .font(.system(size: fontSize - 4, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.purple)
                    .cornerRadius(10)
            }
            Text(category.name)
                .font(.system(size: fontSize - 1, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.06), radius: 5, x: 0, y: 2)
    }
}

// MARK: - Category Question List

struct QACategoryView: View {
    let category: QACategory
    let service: QAService
    let fontSize: Double

    @State private var questions: [QAListItem] = []
    @State private var isLoading = true
    @State private var selectedItem: QAListItem?

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if questions.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary)
                    Text("No questions found.")
                        .font(.system(size: fontSize - 1))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
            } else {
                List(questions) { item in
                    Button { selectedItem = item } label: {
                        HStack {
                            Text(item.title)
                                .font(.system(size: fontSize - 1))
                                .foregroundColor(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(Color(.tertiaryLabel))
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $selectedItem) { item in
            QADetailSheet(item: item, service: service, fontSize: fontSize)
        }
        .task {
            questions = await service.loadQuestions(catid: category.id)
            isLoading = false
        }
    }
}

// MARK: - Detail Sheet

struct QADetailSheet: View {
    let item: QAListItem
    let service: QAService
    let fontSize: Double

    @State private var detail: QADetail?
    @State private var isLoading = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let d = detail {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            // Question with purple left accent
                            HStack(alignment: .top, spacing: 0) {
                                Rectangle()
                                    .fill(Color.purple)
                                    .frame(width: 4)
                                    .cornerRadius(2)
                                Text(d.question)
                                    .font(.system(size: fontSize + 1, weight: .bold))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 14)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .background(Color(.secondarySystemGroupedBackground))
                            .cornerRadius(12)
                            .clipped()

                            if !d.answers.isEmpty {
                                Text("ANSWER")
                                    .font(.system(size: fontSize - 4, weight: .semibold))
                                    .foregroundColor(.purple)
                                    .tracking(1.2)
                                    .padding(.horizontal, 2)

                                // All paragraphs in one unified card
                                VStack(alignment: .leading, spacing: 0) {
                                    ForEach(Array(d.answers.enumerated()), id: \.offset) { index, paragraph in
                                        if index > 0 {
                                            Divider().padding(.horizontal, 16)
                                        }
                                        Text(paragraph)
                                            .font(.system(size: fontSize - 1))
                                            .foregroundColor(.primary)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .lineSpacing(5)
                                            .padding(16)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                                .background(Color(.secondarySystemGroupedBackground))
                                .cornerRadius(12)
                            }
                        }
                        .padding(16)
                    }
                    .background(Color(.systemGroupedBackground))
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 36))
                            .foregroundColor(.secondary)
                        Text("Could not load this question.")
                            .font(.system(size: fontSize - 1))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task {
            detail = await service.fetchDetail(qid: item.id)
            isLoading = false
        }
    }
}
