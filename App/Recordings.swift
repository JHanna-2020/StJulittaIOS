import SwiftUI
import Combine
import FirebaseFirestore

// MARK: - Playlist Store

class PlaylistStore: ObservableObject {
    @Published var dynamicPlaylists: [YouTubePlaylist] = []

    private let db = Firestore.firestore()

    func load() {
        db.collection("playlists")
            .order(by: "createdAt")
            .addSnapshotListener { snapshot, _ in
                guard let snapshot else { return }
                let playlists = snapshot.documents.compactMap { doc -> YouTubePlaylist? in
                    guard let title = doc["title"] as? String,
                          let playlistId = doc["playlistId"] as? String else { return nil }
                    return YouTubePlaylist(
                        title: title,
                        playlistId: playlistId,
                        docId: doc.documentID,
                        imageURL: doc["imageURL"] as? String
                    )
                }
                DispatchQueue.main.async {
                    self.dynamicPlaylists = playlists
                }
            }
    }

    func add(title: String, playlistId: String, imageURL: String?) {
        var data: [String: Any] = [
            "title": title,
            "playlistId": playlistId,
            "createdAt": FieldValue.serverTimestamp()
        ]
        if let imageURL { data["imageURL"] = imageURL }
        db.collection("playlists").addDocument(data: data)
    }

    func delete(_ playlist: YouTubePlaylist) {
        guard let docId = playlist.docId else { return }
        db.collection("playlists").document(docId).delete()
    }

    var allPlaylists: [YouTubePlaylist] {
        PlaylistLibrary.sermonPlaylists + dynamicPlaylists
    }
}

// MARK: - Recordings View

struct Recordings: View {
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @StateObject private var store = PlaylistStore()

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], spacing: 20) {
                    ForEach(store.allPlaylists) { playlist in
                        NavigationLink {
                            SermonPlaylistView(
                                title: playlist.title,
                                playlistId: playlist.playlistId
                            )
                        } label: {
                            VStack {
                                if let imageURL = playlist.imageURL, let url = URL(string: imageURL) {
                                    AsyncImage(url: url) { image in
                                        image.resizable().scaledToFit()
                                    } placeholder: {
                                        ProgressView()
                                    }
                                    .frame(width: 100, height: 100)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                } else if UIImage(named: playlist.title) != nil {
                                    Image(playlist.title)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 100)
                                } else {
                                    Image(systemName: "play.rectangle.fill")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 100, height: 70)
                                        .foregroundColor(.red)
                                }

                                Text(playlist.title)
                                    .font(.system(size: appFontSize + 2, weight: .semibold))
                                    .foregroundColor(.primary)
                                    .multilineTextAlignment(.center)
                                    .padding(12)
                                    .background(Color(.systemGray6))
                                    .cornerRadius(12)
                            }
                        }
                    }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 24)
            }
            .navigationTitle("Recordings")
            .onAppear { store.load() }
        }
    }
}
