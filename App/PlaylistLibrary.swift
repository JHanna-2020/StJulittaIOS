//
//  PlaylistLibrary.swift
//  App
//
//  Created by John Hanna on 3/11/26.
//

import Foundation

struct PlaylistLibrary {

    static let sermonPlaylists: [YouTubePlaylist] = [
        YouTubePlaylist(
            title: "Sunday Liturgies",
            playlistId: Config.sundayservicespl
        ),
        YouTubePlaylist(
            title: "Vespers and Bible Study",
            playlistId: Config.biblestudypl
        ),
        YouTubePlaylist(
            title: "Orthodox Faith Meeting",
            playlistId: Config.orthodoxfaithpl
        ),
        YouTubePlaylist(title: "Holy Week 2026", playlistId: Config.HolyWeek26)

        

    ]

}

