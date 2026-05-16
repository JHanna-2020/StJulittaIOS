# St. Julitta iOS App

The official iOS app for **St. Julitta Coptic Orthodox Church** in Pearland, TX. Built with SwiftUI and Firebase.

## Features

| Tab | Feature | Description |
|-----|---------|-------------|
| Church | Announcements | Push notifications with inline image attachments and full-screen viewer |
| Church | Church Calendar | Monthly calendar with Coptic feasts and upcoming event banner on home screen |
| Church | New Members | Registration form that submits to a Google Sheet via Apps Script |
| Church | Signal Group | Deep link to join the church Signal group |
| Church | About | Info about the parish, priest, diocese, and bishop |
| Church | Donation | Zelle email (copy to clipboard) and mailing address |
| Church | Confessions | Browse available slots, book a 15-minute appointment, receive a 1-hour reminder notification, and cancel |
| Church | Diocese Q&A | Browse and search theological Q&A by category |
| Media | Recordings | YouTube sermon playlists with in-app player; matching MP3s stream from Google Drive with download support |
| Media | Hymns Corner | Google Drive folder browser — audio player, PDF viewer, or web link per file |
| Media | Resources | Curated list of spiritual apps and websites loaded dynamically from Firestore |
| Media | Socials | Links to YouTube, Facebook, Instagram, and the church website |
| Personal | Reminders | Agpeya hour and daily prayer reminders with per-day scheduling |
| Personal | Notes | Private personal notes stored on device |
| Settings | Settings | Font size (12–30pt), light/dark/system theme, notification preferences |
| Widget | Home Screen Widget | WidgetKit extension showing the next upcoming church event (small + medium sizes) |

## Requirements

- Xcode 15+
- iOS 16+ deployment target
- Firebase project with Firestore and FCM enabled (`GoogleService-Info.plist`)
- `Config.swift` (gitignored — see setup below)

## Setup

**1. Clone the repo**
```bash
git clone https://github.com/JHanna-2020/StJulittaApp.git
cd StJulittaApp
```

**2. Create `Config.swift`**

This file is gitignored and must be created manually before building:

```swift
// App/Config.swift
enum Config {
    static let sundaysermonspl   = "YOUR_SUNDAY_SERMONS_PLAYLIST_ID"
    static let biblestudypl      = "YOUR_BIBLE_STUDY_PLAYLIST_ID"
    static let orthodoxfaithpl   = "YOUR_ORTHODOX_FAITH_PLAYLIST_ID"
    static let holyweekpl        = "YOUR_HOLY_WEEK_PLAYLIST_ID"
    static let driveFolder       = "YOUR_HYMNS_DRIVE_FOLDER_ID"
    static let sermonsFolder     = "YOUR_SERMONS_DRIVE_FOLDER_ID"
}
```

**3. Add `GoogleService-Info.plist`**

Download from the Firebase console and place it in the `App/` directory. Required for Firestore, FCM push notifications, and Firebase Authentication (admin login).

**4. Open and run**
```
open App.xcodeproj
```
Press `Cmd+R` to build and run.

## Architecture

### Navigation

`AppApp.swift` → `AppViewController` shows a `LoadingScreen` splash that preloads images, then transitions to `ContentView` — a tab-based grid of navigation tiles. An onboarding carousel appears on first launch and after each app update (version-gated via `UserDefaults`).

### API Proxy

All external API calls go through a **Cloudflare Worker** at `https://api.media-d35.workers.dev`. The worker holds API keys server-side; the app sends a POST with a `service` or `endpoint` parameter. This covers:

- **YouTube Data API** — playlist video fetching and pagination
- **Google Drive API** — hymns folder browsing
- **Google Calendar API** — church event fetching
- **Resend** — confession booking and cancellation emails to the priest
- **FCM** — push notification delivery for announcements

### State Management

- `@AppStorage` for user preferences (`appFontSize`, `appearanceMode`, `myBookedSlotID`, etc.)
- `@StateObject` / `ObservableObject` for service classes (`YouTubeAPIService`, `AudioPlayerViewModel`, `ConfessionStore`)
- `UserDefaults` for calendar event cache and reminder configuration
- Calendar events are shared with the widget via an **App Group**

### Audio Playback

`AudioPlayerViewModel` streams MP3s from Google Drive via `AVPlayer`. Integrates with `MPRemoteCommandCenter` for lock-screen controls and `MPNowPlayingInfoCenter` for metadata. Supports previous/next track navigation and a sleep timer.

### Confession Booking Privacy

Booker name and phone number are **not stored in Firestore**. Only `isBooked: true` is written to the database. Name and phone are saved locally in `UserDefaults` on the booker's device and sent to the priest via email only. They are cleared locally when the booking is cancelled.

### Push Notifications

FCM topics are used for announcements (`allUsers` topic). The admin panel in-app sends notifications via the Cloudflare Worker. Confession reminders are **local notifications** scheduled 1 hour before the booked slot using `UNCalendarNotificationTrigger`.

## Key Files

| File | Purpose |
|------|---------|
| `ContentView.swift` | Main tab grid, loading screen, onboarding trigger |
| `Confessions.swift` | Slot booking, cancellation, local reminder, admin schedule management |
| `Notifications.swift` | Admin panel — send announcements, manage resources, admin auth |
| `ChurchCalendar.swift` | Monthly calendar grid + event list via Google Calendar |
| `Hymns.swift` | Google Drive folder browser with audio/PDF/web routing |
| `Recordings.swift` | YouTube playlist browser |
| `YouTubeAPIService.swift` | Paginated YouTube playlist fetching via proxy |
| `AudioPlayerView.swift` | Full audio player UI with lock-screen controls |
| `Reminders.swift` | Prayer reminder scheduling via `UNCalendarNotificationTrigger` |
| `ResourceModel.swift` | Dynamic resource list loaded from Firestore |
| `Config.swift` | *(gitignored)* Playlist IDs and Drive folder ID constants |

## Admin Access

The admin panel is accessible from the Settings screen. Admin accounts are managed in Firebase Authentication. Admins can:

- Send announcements with image attachments
- Manage confession slots (one-time and recurring schedules)
- Manage the dynamic resources list (iOS and Android URLs)
- Manage sermon playlists
## Worker 
The worker stored on this repo is a copy of the one stored on cloudflare. IT DOES NOT REPLACE IT. It is just a backup in case needed 

## Privacy Policy

See [`PrivacyPolicy.md`](PrivacyPolicy.md) or [`privacy-policy.html`](privacy-policy.html).
