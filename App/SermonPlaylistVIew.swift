//
//  SermonsPlaylistVIew.swift
//  App
//
//  Created by John Hanna on 3/11/26.
//
import SwiftUI
import Combine

struct SermonPlaylistView: View {

    let title: String
    @StateObject private var api: YouTubeAPIService
    @StateObject private var driveService = DriveService()
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @State private var searchText = ""
    @State private var audioLookup: [String: DriveFile] = [:]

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
            if api.loadFailed && filteredVideos.isEmpty {
                LoadFailedView(message: "The videos couldn't be loaded.", fontSize: appFontSize, retry: api.fetchVideos)
            } else if !searchText.isEmpty && filteredVideos.isEmpty {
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
                List {
                    ForEach(filteredVideos) { video in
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
                        .onAppear {
                            if video.id == api.videos.last?.id { api.fetchVideos() }
                        }
                    }
                    if api.loadFailed {
                        Button("Couldn't load more videos. Try Again", action: api.fetchVideos)
                            .font(.system(size: appFontSize))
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
            if api.videos.isEmpty { api.fetchVideos() }
            driveService.fetchFiles(folderID: Config.sermonsFolder)
        }
        // Searching has to cover the whole playlist, so load the remaining pages while a search is active.
        .onChange(of: searchText) { _, text in
            if !text.isEmpty { api.fetchVideos() }
        }
        .onChange(of: api.videos.count) {
            if !searchText.isEmpty { api.fetchVideos() }
        }
        .onChange(of: driveService.files) { _, files in
            let audioFiles = files.filter { $0.mimeType.contains("audio") }
            let pairs: [(String, DriveFile)] = audioFiles.map { ($0.nameWithoutExtension.trimmingCharacters(in: .whitespaces).lowercased(), $0) }
            audioLookup = Dictionary(pairs, uniquingKeysWith: { first, _ in first })
        }
    }
}
