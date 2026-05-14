//
//  SermonsPlaylistVIew.swift
//  App
//
//  Created by John Hanna on 3/11/26.
//
import SwiftUI

struct SermonPlaylistView: View {

    let title: String
    @StateObject private var api: YouTubeAPIService
    @StateObject private var driveService = DriveService()
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @State private var searchText = ""

    var audioLookup: [String: DriveFile] {
        Dictionary(
            driveService.files
                .filter { $0.mimeType.contains("audio") }
                .map { file in
                    let t = URL(fileURLWithPath: file.name)
                        .deletingPathExtension().lastPathComponent
                        .trimmingCharacters(in: .whitespaces)
                        .lowercased()
                    return (t, file)
                },
            uniquingKeysWith: { first, _ in first }
        )
    }

    init(title: String, playlistId: String) {
        self.title = title
        _api = StateObject(
            wrappedValue: YouTubeAPIService(playlistId: playlistId)
        )
    }

    var filteredVideos: [YouTubeVideo] {
        if searchText.isEmpty { return api.videos }
        return api.videos.filter { $0.title.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        Group {
            if !searchText.isEmpty && filteredVideos.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 40, weight: .thin))
                        .foregroundColor(.secondary)
                    Text("No results for \"\(searchText)\"")
                        .font(.system(size: appFontSize))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(filteredVideos) { video in
                    NavigationLink {
                        SermonView(
                            video: video,
                            audioFile: audioLookup[video.title.trimmingCharacters(in: .whitespaces).lowercased()]
                        )
                    } label: {
                        HStack(spacing: 12) {
                            AsyncImage(url: URL(string: video.thumbnail)) { image in
                                image
                                    .resizable()
                                    .scaledToFill()
                            } placeholder: {
                                ProgressView()
                            }
                            .frame(width: 120, height: 70)
                            .clipped()
                            .cornerRadius(8)

                            Text(video.title)
                                .font(.system(size: appFontSize + 2, weight: .semibold))
                                .multilineTextAlignment(.leading)
                                .foregroundColor(.primary)
                        }
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Enter Date")
        .navigationTitle(title)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(title)
                    .font(.system(size: appFontSize + 6, weight: .bold))
                    .foregroundColor(.primary)
            }
        }
        .onAppear {
            api.fetchVideos()
            driveService.fetchFiles(folderID: Config.sermonsFolder)
        }
    }
}
