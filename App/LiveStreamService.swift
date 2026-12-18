import Foundation
import Combine

class LiveStreamService: ObservableObject {
    @Published var liveVideoId: String? = nil

    private var timer: AnyCancellable?

    func startPolling() {
        check()
        timer = Timer.publish(every: 60, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.check() }
    }

    func stopPolling() {
        timer = nil
    }

    private func check() {
        let endpoint = "https://www.googleapis.com/youtube/v3/search?part=snippet&channelId=\(Config.youtubeChannelId)&eventType=live&type=video&maxResults=1"

        WorkerClient.post([
            "service": "youtube",
            "endpoint": endpoint
        ]) { [weak self] data, _, _ in
            guard let data else { return }
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let items = json?["items"] as? [[String: Any]]
            let videoId = (items?.first?["id"] as? [String: Any])?["videoId"] as? String
            DispatchQueue.main.async {
                self?.liveVideoId = videoId
            }
        }
    }
}
