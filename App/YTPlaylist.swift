//
//  YTPlaylist.swift
//  App
//
//  Created by John Hanna on 3/11/26.
//
import UIKit

struct YouTubePlaylist: Identifiable {
    let id = UUID()
    let title: String
    let playlistId: String
    var docId: String? = nil
    var imageURL: String? = nil

    /// The picture built into the app for this playlist, if there is one. "Sermons" has its own name
    /// because it differs only by case from the "sermons" home-screen icon.
    var bundledImageName: String? {
        let name = title == "Sermons" ? "Sermons Playlist" : title
        return UIImage(named: name) == nil ? nil : name
    }
}
