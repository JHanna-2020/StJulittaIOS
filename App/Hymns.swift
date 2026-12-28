import SwiftUI
import AVKit
import PDFKit
import Combine

struct Hymns: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16

    var body: some View {
        DriveFolderView(folderID: Config.driveFolder, title: "Hymns Corner", appFontSize: appFontSize)
    }
}

// MARK: - Folder View

struct DriveFolderView: View {
    let folderID: String
    let title: String
    let appFontSize: Double
    /// Lists files by creation date (newest first) instead of alphabetically.
    let newestFirst: Bool

    @StateObject private var service = DriveService()
    @State private var searchText = ""

    init(folderID: String, title: String, appFontSize: Double, newestFirst: Bool = false) {
        self.folderID = folderID
        self.title = title
        self.appFontSize = appFontSize
        self.newestFirst = newestFirst
    }

    private var filteredFiles: [DriveFile] {
        if searchText.isEmpty { return service.files }
        return service.files.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        Group {
            if service.isLoading {
                ProgressView("Loading…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if service.isOffline && service.files.isEmpty {
                LoadFailedView(message: "These files couldn't be loaded.", fontSize: appFontSize, retry: load)
            } else if filteredFiles.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if service.isOffline { SavedInformationLine(fontSize: appFontSize) }
                        ForEach(filteredFiles) { file in
                            fileRow(for: file)
                        }
                    }
                    .padding()
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search")
        .onAppear(perform: load)
    }

    private func load() {
        service.fetchFiles(folderID: folderID, newestFirst: newestFirst)
    }

    @ViewBuilder
    private func fileRow(for file: DriveFile) -> some View {
        if file.isFolder {
            NavigationLink(destination:
                DriveFolderView(folderID: file.id, title: file.name, appFontSize: appFontSize, newestFirst: newestFirst)
            ) {
                RowView(file: file, appFontSize: appFontSize)
            }
            .buttonStyle(.plain)
        } else if file.mimeType.contains("audio") {
            let audioFiles = filteredFiles.filter { $0.mimeType.contains("audio") }
            let index = audioFiles.firstIndex(where: { $0.id == file.id }) ?? 0
            NavigationLink(destination: AudioPlayerView(files: audioFiles, startIndex: index, appFontSize: appFontSize)) {
                RowView(file: file, appFontSize: appFontSize)
            }
            .buttonStyle(.plain)
        } else if file.mimeType == "application/pdf" {
            NavigationLink(destination: PDFViewer(file: file)) {
                RowView(file: file, appFontSize: appFontSize)
            }
            .buttonStyle(.plain)
        } else {
            Button {
                if let link = URL(string: "https://drive.google.com/file/d/\(file.id)/view") {
                    UIApplication.shared.open(link)
                }
            } label: {
                RowView(file: file, appFontSize: appFontSize, isExternalLink: true)
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "folder")
                .font(.system(size: 52, weight: .thin))
                .foregroundColor(.secondary)
            Text("No files found")
                .font(.system(size: appFontSize))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Row

struct RowView: View {
    let file: DriveFile
    let appFontSize: Double
    var isExternalLink: Bool = false

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: iconName)
                .font(.system(size: appFontSize * 0.9, weight: .medium))
                .foregroundColor(.white)
                .frame(width: 40, height: 40)
                .background(iconColor)
                .clipShape(RoundedRectangle(cornerRadius: 10))

            Text((file.name as NSString).deletingPathExtension)
                .font(.system(size: appFontSize, weight: .medium))
                .foregroundColor(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Spacer()

            Image(systemName: isExternalLink ? "arrow.up.right" : "chevron.right")
                .font(.caption)
                .foregroundColor(Color(.tertiaryLabel))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private var iconName: String {
        if file.isFolder { return "folder.fill" }
        if file.mimeType.contains("audio") { return "headphones" }
        if file.mimeType == "application/pdf" { return "doc.text.fill" }
        return "doc.fill"
    }

    private var iconColor: Color {
        if file.isFolder { return .blue }
        if file.mimeType.contains("audio") { return .purple }
        if file.mimeType == "application/pdf" { return .red }
        return Color(.systemGray)
    }
}

// MARK: - Models

struct DriveResponse: Decodable {
    let files: [DriveFile]
    let nextPageToken: String?
}

struct DriveFile: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let mimeType: String

    var isFolder: Bool {
        mimeType == "application/vnd.google-apps.folder"
    }

    var nameWithoutExtension: String {
        (name as NSString).deletingPathExtension
    }

    var streamURL: URL? {
        URL(string: "https://drive.google.com/uc?export=download&id=\(id)")
    }
}

// MARK: - Service

class DriveService: ObservableObject {
    @Published var files: [DriveFile] = []
    @Published var isLoading = false
    @Published var isOffline = false

    private func cacheKey(for folderID: String) -> String { "drive_files_\(folderID)" }

    private func loadCache(folderID: String) {
        let key = cacheKey(for: folderID)
        guard let data = UserDefaults.standard.data(forKey: key),
              let cached = try? JSONDecoder().decode([DriveFile].self, from: data) else { return }
        files = cached
    }

    private func saveCache(files: [DriveFile], folderID: String) {
        let key = cacheKey(for: folderID)
        if let encoded = try? JSONEncoder().encode(files) {
            UserDefaults.standard.set(encoded, forKey: key)
        }
    }

    func fetchFiles(folderID: String, newestFirst: Bool = false) {
        loadCache(folderID: folderID)

        // Cached files stay on screen while the list refreshes.
        isLoading = files.isEmpty

        var endpoint = "https://www.googleapis.com/drive/v3/files?q=%27\(folderID)%27+in+parents+and+trashed=false&fields=nextPageToken,files(id,name,mimeType)&pageSize=1000&includeItemsFromAllDrives=true&supportsAllDrives=true"
        if newestFirst {
            // Let Drive sort by upload date; files are then kept in that order below.
            endpoint += "&orderBy=createdTime+desc"
        }
        let firstPage = endpoint

        Task { @MainActor in
            defer { isLoading = false }
            do {
                // Drive returns a folder in pages; without following nextPageToken, large folders are cut off.
                var all: [DriveFile] = []
                var pageToken: String?
                for _ in 0..<10 { // safety cap: 10,000 files
                    var pageEndpoint = firstPage
                    if let token = pageToken?.addingPercentEncoding(withAllowedCharacters: .alphanumerics) {
                        pageEndpoint += "&pageToken=\(token)"
                    }
                    let (data, _) = try await WorkerClient.post(["service": "drive", "endpoint": pageEndpoint])
                    let page = try JSONDecoder().decode(DriveResponse.self, from: data)
                    all += page.files
                    guard let next = page.nextPageToken, !next.isEmpty else { break }
                    pageToken = next
                }
                files = newestFirst
                    ? Self.sortedNewestFirst(all.map(Self.withTidyNewsletterName))
                    : all.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                isOffline = false
                saveCache(files: files, folderID: folderID)
            } catch {
                isOffline = true
            }
        }
    }
}

// MARK: - Newest-First Sorting

extension DriveService {
    /// Sorts by the date written in each file name (newest first). Files without a date
    /// keep Drive's order (upload date, newest first) after the dated ones.
    static func sortedNewestFirst(_ files: [DriveFile]) -> [DriveFile] {
        files.enumerated().sorted { a, b in
            switch (dateInName(a.element.name), dateInName(b.element.name)) {
            case let (dateA?, dateB?) where dateA != dateB: return dateA > dateB
            case (.some, nil): return true
            case (nil, .some): return false
            default: return a.offset < b.offset
            }
        }
        .map(\.element)
    }

    /// Finds a month/day/year date in a file name, e.g. "Newsletter_11_1_26",
    /// "Newsletter_11.15.26" or "Newsletter_11-8-2026". Doubled separators ("12._27.26") are allowed.
    static func dateInName(_ name: String) -> Date? {
        guard let match = name.firstMatch(of: /(\d{1,2})[._-]+(\d{1,2})[._-]+(\d{4}|\d{2})(?!\d)/),
              let month = Int(match.1), let day = Int(match.2), var year = Int(match.3),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        if year < 100 { year += 2000 }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day))
    }

    /// Shows a newsletter as "Newsletter_mm.dd.yy" however its date was typed. Names with any other
    /// words in them are left alone, so two files from the same day can still be told apart.
    static func withTidyNewsletterName(_ file: DriveFile) -> DriveFile {
        guard file.name.wholeMatch(of: /(?i)newsletter[\s\d._-]*(\.pdf)?/) != nil,
              let date = dateInName(file.name) else { return file }
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        let name = String(format: "Newsletter_%02d.%02d.%02d.pdf", parts.month ?? 0, parts.day ?? 0, (parts.year ?? 0) % 100)
        return DriveFile(id: file.id, name: name, mimeType: file.mimeType)
    }
}

// MARK: - PDF Viewer

struct PDFViewer: View {
    let file: DriveFile

    @State private var loadFailed = false

    private var url: URL? { file.streamURL }

    var body: some View {
        Group {
            if let url, !loadFailed {
                PDFKitView(url: url, onFailure: { loadFailed = true })
            } else {
                Text("Unable to load PDF")
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle((file.name as NSString).deletingPathExtension)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PDFKitView: UIViewRepresentable {
    let url: URL
    let onFailure: () -> Void

    static let cache = NSCache<NSURL, NSData>()

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        loadPDF(into: pdfView)
        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {}

    private func loadPDF(into pdfView: PDFView) {
        if let cachedData = Self.cache.object(forKey: url as NSURL) {
            pdfView.document = PDFDocument(data: cachedData as Data)
            return
        }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            DispatchQueue.main.async {
                // Only cache real PDFs, so an error page isn't shown as a blank document from then on.
                guard let data, let document = PDFDocument(data: data) else { return onFailure() }
                Self.cache.setObject(data as NSData, forKey: url as NSURL)
                pdfView.document = document
            }
        }.resume()
    }
}

#Preview {
    Hymns()
}
