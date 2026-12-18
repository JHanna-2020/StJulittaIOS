import SwiftUI

struct SermonView: View {

    let video: YouTubeVideo
    let audioFile: DriveFile?
    @AppStorage("appFontSize") var appFontSize: Double = 16

    @State private var downloadState: DownloadState = .idle
    @State private var shareURL: URL?
    @State private var downloadObservation: NSKeyValueObservation?

    enum DownloadState {
        case idle, downloading(Double), done, error(String)
    }

    init(video: YouTubeVideo, audioFile: DriveFile? = nil) {
        self.video = video
        self.audioFile = audioFile
    }

    private var isDownloading: Bool {
        if case .downloading = downloadState { return true }
        return false
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {

                YouTubePlayer(videoID: video.videoId)
                    .frame(height: 250)
                    .cornerRadius(12)
                    .padding(.horizontal)

                Text(video.title)
                    .font(.system(size: appFontSize + 4, weight: .semibold))
                    .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    .textSelection(.enabled)

                if let file = audioFile {
                    NavigationLink {
                        AudioPlayerView(file: file, appFontSize: appFontSize)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "headphones")
                                .font(.system(size: 22))
                                .foregroundColor(.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Listen as Audio")
                                    .font(.system(size: appFontSize, weight: .semibold))
                                    .foregroundColor(.primary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                        }
                        .padding(16)
                        .background(Color(.secondarySystemGroupedBackground))
                        .cornerRadius(12)
                        .padding(.horizontal)
                    }
                    .buttonStyle(.plain)

                    Button(action: { startDownload(file: file) }) {
                        HStack(spacing: 14) {
                            downloadIcon
                            VStack(alignment: .leading, spacing: 2) {
                                Text(downloadLabel)
                                    .font(.system(size: appFontSize, weight: .semibold))
                                    .foregroundColor(.primary)
                                if case .downloading(let progress) = downloadState {
                                    ProgressView(value: progress)
                                        .tint(.accentColor)
                                } else {
                                    Text("Save to your device")
                                        .font(.system(size: appFontSize - 3))
                                        .foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .padding(16)
                        .background(Color(.secondarySystemGroupedBackground))
                        .cornerRadius(12)
                        .padding(.horizontal)
                    }
                    .buttonStyle(.plain)
                    .disabled(isDownloading)
                    .sheet(item: $shareURL) { url in
                        ShareSheet(url: url)
                    }
                }

                Spacer(minLength: 20)
            }
            .padding(.top)
        }
        .navigationTitle("Recording")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Download

    private var downloadIcon: some View {
        Group {
            switch downloadState {
            case .idle:
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 22))
                    .foregroundColor(.accentColor)
            case .downloading:
                ProgressView()
                    .frame(width: 22, height: 22)
            case .done:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.green)
            case .error:
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.red)
            }
        }
    }

    private var downloadLabel: String {
        switch downloadState {
        case .idle:          return "Download MP3"
        case .downloading:   return "Downloading…"
        case .done:          return "Saved — tap to share again"
        case .error(let m):  return m
        }
    }

    private func destURL(for file: DriveFile) -> URL {
        // Keep only the last path component so a Drive file name like "../x" can't escape tmp/.
        var baseName = URL(fileURLWithPath: file.name).lastPathComponent
        if baseName.isEmpty || baseName == "." || baseName == ".." || baseName == "/" { baseName = file.id }
        let fileName = baseName.hasSuffix(".mp3") ? baseName : baseName + ".mp3"
        return FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
    }

    private func startDownload(file: DriveFile) {
        guard case .idle = downloadState else {
            if case .done = downloadState { shareURL = destURL(for: file) }
            return
        }
        guard let url = file.streamURL else {
            downloadState = .error("Invalid URL")
            return
        }

        downloadState = .downloading(0)
        let dest = destURL(for: file)

        let task = URLSession.shared.downloadTask(with: url) { tempURL, _, error in
            DispatchQueue.main.async {
                downloadObservation = nil
                if let error {
                    downloadState = .error("Download failed: \(error.localizedDescription)")
                    return
                }
                guard let tempURL else {
                    downloadState = .error("Download failed")
                    return
                }
                try? FileManager.default.removeItem(at: dest)
                do {
                    try FileManager.default.moveItem(at: tempURL, to: dest)
                    downloadState = .done
                    shareURL = dest
                } catch {
                    downloadState = .error("Could not save file")
                }
            }
        }

        downloadObservation = task.progress.observe(\.fractionCompleted) { progress, _ in
            DispatchQueue.main.async {
                downloadState = .downloading(progress.fractionCompleted)
            }
        }

        task.resume()
    }
}

// MARK: - Share sheet

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
