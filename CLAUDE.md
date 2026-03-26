# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

iOS app for St. Julitta Coptic Orthodox Church (Pearland, TX), built with SwiftUI. The app provides sermon recordings, hymns, church calendar, new member forms, and community resources.

## Build & Development

- **Open project:** `open App.xcodeproj` in the root directory
- **Build/Run:** Use Xcode (Cmd+R to run, Cmd+B to build)
- **Tests:** Cmd+U in Xcode, or `xcodebuild test -scheme App -destination 'platform=iOS Simulator,name=iPhone 16'`
- **Single test:** Run a specific test class via Xcode's test navigator

There is no Makefile, SPM package, or CLI build script — all builds go through Xcode.

## Sensitive Configuration

`Config.swift` is `.gitignore`'d and must never be committed. It contains:
- YouTube playlist IDs (referenced as `Config.orthodoxfaithpl`, `Config.biblestudypl`, `Config.sundaysermonspl`)
- Google Drive folder ID (`Config.driveFolder`)

If `Config.swift` is missing, the app will fail to compile. Create it with the required constants.

## Architecture

### Navigation Structure

`AppViewController` shows a `LoadingScreen` splash (preloads images), then transitions to `ContentView`, a 2-column grid of 10 navigation tiles.

### API Proxy Pattern

All external API calls (YouTube, Google Drive, Google Calendar) are proxied through a Cloudflare Worker at `https://api.media-d35.workers.dev`. This worker holds the real API keys server-side. The app sends a POST with an `endpoint` parameter telling the worker which API to call.

- **YouTube**: `YouTubeAPIService` fetches playlist videos via the proxy
- **Google Drive**: `DriveService` in `Hymns.swift` browses folders and files
- **Google Calendar**: `CalendarService` in `ChurchCalendar.swift` fetches events for `admin@stjulittapearland.org`

### State Management

- `@AppStorage` for persistent user preferences: `appFontSize` (12–30pt), `theme`, `appearanceMode`
- `@StateObject` for service objects (`YouTubeAPIService`, `AudioPlayerViewModel`)
- `@Published` + `ObservableObject` for service classes
- Calendar events are cached in `UserDefaults`

### Audio Playback

`AudioPlayerViewModel` manages an `AVPlayer` streaming audio from Google Drive (`https://drive.google.com/uc?export=download&id=...`). It integrates with `MPRemoteCommandCenter` for lock-screen controls and `MPNowPlayingInfoCenter` for metadata.

### Key Files

| File | Purpose |
|------|---------|
| `ContentView.swift` | App entry point, loading screen, main grid navigation |
| `PlaylistLibrary.swift` | Static list of YouTube playlists (uses `Config` constants) |
| `YouTubeAPIService.swift` | Fetches & paginates YouTube playlist videos via proxy |
| `Hymns.swift` | Google Drive folder browser; routes to audio player, PDF viewer, or web |
| `ChurchCalendar.swift` | Monthly calendar grid + event list; fetches from Google Calendar via proxy |
| `AudioPlayerView.swift` + `AudioPlayerViewModel.swift` | Full-featured audio player with remote controls |
| `NewComers.swift` | New member form; POSTs to Google Apps Script webhook |
| `ResourceModel.swift` | Loads `resources.json` from app bundle |
| `Config.swift` | *(gitignored)* Playlist IDs and Drive folder ID constants |

### External Integrations

- **Firebase**: Configured (FCM for push notifications, Firestore) — `GoogleService-Info.plist` present
- **Google Apps Script**: New member form submissions post to a webhook that writes to a Google Sheet
- **YouTubeiOSPlayerHelper**: Used for in-app YouTube video playback in `SermonPlaylistView`
- **Signal**: Deep link to join church group (`https://signal.group/...`)
- **Sunday School**: Opens external site in Safari with confirmation dialog
