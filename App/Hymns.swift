import SwiftUI
import AVKit
import PDFKit
import Combine

struct Hymns: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16

    var body: some View {
        NavigationView {
            DriveFolderView(folderID: Config.driveFolder, title: "Hymns Corner", appFontSize: appFontSize)
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Folder View

struct DriveFolderView: View {
    let folderID: String
    let title: String
    let appFontSize: Double

    @StateObject private var service = DriveService()
    @State private var searchText = ""

    private var filteredFiles: [DriveFile] {
        if searchText.isEmpty { return service.files }
        return service.files.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        Group {
            if service.isLoading {
                ProgressView("Loading…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filteredFiles.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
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
        .onAppear { service.fetchFiles(folderID: folderID) }
    }

    @ViewBuilder
    private func fileRow(for file: DriveFile) -> some View {
        if file.isFolder {
            NavigationLink(destination:
                DriveFolderView(folderID: file.id, title: file.name, appFontSize: appFontSize)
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

    func fetchFiles(folderID: String) {
        loadCache(folderID: folderID)

        guard let workerURL = URL(string: "https://api.media-d35.workers.dev/") else { return }

        isLoading = true

        var request = URLRequest(url: workerURL)
        request.httpMethod = "POST"

        let endpoint = "https://www.googleapis.com/drive/v3/files?q=%27\(folderID)%27+in+parents+and+trashed=false&fields=files(id,name,mimeType)&includeItemsFromAllDrives=true&supportsAllDrives=true"
        let body: [String: Any] = ["service": "drive", "endpoint": endpoint]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")

        URLSession.shared.dataTask(with: request) { data, _, error in
            if error != nil {
                DispatchQueue.main.async {
                    self.isLoading = false
                    self.isOffline = true
                }
                return
            }
            guard let data = data else {
                DispatchQueue.main.async {
                    self.isLoading = false
                    self.isOffline = true
                }
                return
            }
            DispatchQueue.main.async {
                if let decoded = try? JSONDecoder().decode(DriveResponse.self, from: data) {
                    let sorted = decoded.files.sorted { $0.name < $1.name }
                    self.files = sorted
                    self.isOffline = false
                    self.saveCache(files: sorted, folderID: folderID)
                } else {
                    self.isOffline = self.files.isEmpty ? true : true
                }
                self.isLoading = false
            }
        }.resume()
    }
}

// MARK: - PDF Viewer

struct PDFViewer: View {
    let file: DriveFile

    private var url: URL? { file.streamURL }

    var body: some View {
        Group {
            if let url {
                PDFKitView(url: url)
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
            guard let data else { return }
            Self.cache.setObject(data as NSData, forKey: url as NSURL)
            DispatchQueue.main.async {
                pdfView.document = PDFDocument(data: data)
            }
        }.resume()
    }
}

#Preview {
    Hymns()
}
