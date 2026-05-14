import SwiftUI

struct SermonView: View {

    let video: YouTubeVideo
    let audioFile: DriveFile?
    @AppStorage("appFontSize") var appFontSize: Double = 16

    @State private var downloadState: DownloadState = .idle
    @State private var shareURL: URL?

    enum DownloadState {
        case idle, downloading(Double), done, error(String)
    }

    init(video: YouTubeVideo, audioFile: DriveFile? = nil) {
        self.video = video
        self.audioFile = audioFile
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
                    // Listen as Audio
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
                                Text("MP3 · Google Drive")
                                    .font(.system(size: appFontSize - 3))
                                    .foregroundColor(.secondary)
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

                    // Download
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
                    .disabled({
                        if case .downloading = downloadState { return true }
                        return false
                    }())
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

    // MARK: - Download helpers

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

    private func startDownload(file: DriveFile) {
        guard case .idle = downloadState else {
            if case .done = downloadState { presentShare() }
            return
        }
        downloadState = .downloading(0)

        let urlString = "https://drive.google.com/uc?export=download&id=\(file.id)"
        guard let url = URL(string: urlString) else {
            downloadState = .error("Invalid URL")
            return
        }

        let fileName = file.name.hasSuffix(".mp3") ? file.name : file.name + ".mp3"
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)

        let task = URLSession.shared.downloadTask(with: url) { tempURL, _, error in
            DispatchQueue.main.async {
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

        // Track progress
        let observation = task.progress.observe(\.fractionCompleted) { progress, _ in
            DispatchQueue.main.async {
                downloadState = .downloading(progress.fractionCompleted)
            }
        }
        // Retain observation for the life of the task
        objc_setAssociatedObject(task, "obs", observation, .OBJC_ASSOCIATION_RETAIN)

        task.resume()
    }

    private func presentShare() {
        let fileName = audioFile?.name ?? "sermon.mp3"
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent(
            fileName.hasSuffix(".mp3") ? fileName : fileName + ".mp3"
        )
        if FileManager.default.fileExists(atPath: dest.path) {
            shareURL = dest
        }
    }
}

// MARK: - Share sheet wrapper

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
