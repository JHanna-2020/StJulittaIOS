import Foundation
import Combine

class YouTubeAPIService: ObservableObject {
    
    @Published var videos: [YouTubeVideo] = []
    @Published var loadFailed = false
    var nextPageToken: String? = nil
    var isLoading = false
    let playlistId: String
    private var apiKey: String? = nil
    
    init(playlistId: String) {
        self.playlistId = playlistId
    }
    
    func fetchVideos() {
        
        // Prevent multiple simultaneous requests
        if isLoading { return }
        
        // If we already loaded videos and there is no next page, stop
        if !videos.isEmpty && nextPageToken == nil { return }
        
        isLoading = true
        loadFailed = false
        
        var endpoint = "https://www.googleapis.com/youtube/v3/playlistItems?part=snippet&maxResults=50&playlistId=\(playlistId)"
        
        if let token = nextPageToken {
            endpoint += "&pageToken=\(token)"
        }

        let body: [String: Any] = [
            "service": "youtube",
            "endpoint": endpoint
        ]

        WorkerClient.post(body) { data, response, error in
            
            guard let data = data else {
                self.failLoading()
                return
            }
            
            do {
                
                guard
                    let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                    let items = json["items"] as? [[String: Any]]
                else {
                    self.failLoading()
                    return
                }
                
                let token = json["nextPageToken"] as? String
                var loadedVideos: [YouTubeVideo] = []
                
                for item in items {
                    
                    guard let snippet = item["snippet"] as? [String: Any] else { continue }
                    
                    let title = snippet["title"] as? String ?? ""
                    
                    // Skip deleted/private videos
                    if title == "Deleted video" || title == "Private video" {
                        continue
                    }
                    
                    let resourceId = snippet["resourceId"] as? [String: Any]
                    let videoId = resourceId?["videoId"] as? String ?? ""
                    
                    let thumbnails = snippet["thumbnails"] as? [String: Any]
                    let high = thumbnails?["high"] as? [String: Any]
                    let medium = thumbnails?["medium"] as? [String: Any]
                    
                    // fallback if high doesn't exist
                    let thumbnail =
                    (high?["url"] as? String) ??
                    (medium?["url"] as? String) ??
                    ""
                    
                    let video = YouTubeVideo(
                        title: title,
                        videoId: videoId,
                        thumbnail: thumbnail
                    )
                    
                    loadedVideos.append(video)
                }
                
                DispatchQueue.main.async {
                    self.nextPageToken = token
                    self.videos.append(contentsOf: loadedVideos)
                    self.isLoading = false
                    // A page of only deleted/private videos adds no rows to scroll to, so keep going.
                    if loadedVideos.isEmpty && token != nil { self.fetchVideos() }
                }
                
            } catch {
                #if DEBUG
                print(error)
                #endif
                self.failLoading()
            }
            
        }
    }

    private func failLoading() {
        DispatchQueue.main.async {
            self.isLoading = false
            self.loadFailed = true
        }
    }
}
