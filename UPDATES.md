# St. Julitta iOS App — Update History

## Event Reminders & Clearer Errors
**Unreleased**
- Church events have a **Remind Me** menu (30 minutes, 1 hour, 2 hours or 1 day before); reminders follow the event if it is moved, even when a whole weekly series changes time or day, and are removed if it is cancelled, whenever the app loads the calendar
- Tapping an announcement notification opens Announcements
- Recordings, Hymns, Newsletters and the calendar say when something couldn't be loaded and offer **Try Again**, instead of looking empty
- Admin: a space around a pasted playlist link no longer creates an empty playlist

---

## Bug Fixes & Reliability
**Unreleased**
- Recordings: playlists now load past the first 50 videos, and search covers the whole playlist
- Sermon MP3 downloads save correctly, and a failed download can be retried
- Hymns, newsletters and sermon audio folders with more than 100 files are no longer cut off
- The Sermons playlist picture is built into the app, so it always loads
- Newsletters are always listed as `Newsletter_mm.dd.yy`, and a typo in the date no longer puts one last
- Turning reminders off and on no longer moves them to midnight, and leftover midnight reminders are cleared when the app opens
- Finished audio tracks start from the beginning next time; the play button follows interruptions such as phone calls
- Recordings, Hymns Corner and New Members always show a back button
- New member form: removing a family member no longer risks a crash; a name is required before submitting
- Confessions: all of your bookings can be cancelled, a failed cancellation shows a message, and recurring schedules no longer create duplicate slots
- The app no longer waits for the App Store version check before opening
- The live stream no longer restarts while you watch, and the widget no longer shows past events when offline
- Worker: live-stream check no longer uses the limited YouTube search quota; safer new member form handling; failed Q&A lookups are not cached
- Added offline worker tests (`node --test scripts/worker.test.mjs`) and app regression tests

---

## Diocese Events Tab & Admin Camp Management
**PR #35 · `diocese-tab-and-confession-hub`**
- Added a **Diocese** tab (5th tab) showing diocesan camp events with expandable cards — each card displays the camp theme, scripture verse, who it's for, location (tappable → Google Maps), cost, registration window, contact phone, and a **Register Now** button
- Static camp data (HS Girls, MS Girls, MS Boys summer 2026 camps) is bundled in the app; additional events are pulled live from Firestore (`diocesanCamps` collection)
- Added camp image assets (HS Girls, MS Girls, MS Boys, Elementary) and diocese logo
- Added **Manage Diocese Camps** section to the admin panel — admins can create new camp entries with all fields (title, theme, verse, dates, venue, cost, registration URL, accent color, flyer image) and delete existing ones
- Admin panel refactored: all admin views moved from `Notifications.swift` into a dedicated `AdminView.swift`
- Fixed several typos in `ConfessionGuide.swift` question text

---

## Confession Hub & Navigation Restructure
**PR #34 · `confession-hub-navigation`**
- Added a **Confession Hub** page on the Church tab that groups all confession-related features in one place
- Church tab Confession tile now opens the hub instead of going directly to the booking screen
- Hub contains three sections: **Book a Confession**, **Confession Guide**, and **Kids Confession Guide**
- Removed the Confession Guide and Kids Guide tiles from the Personal tab — Personal tab is now Reminders and Notes only
- Updated onboarding to reflect that the guides are now under the Church tab

---

## App Update Checker, Sunday School & Appearance Fix
**PR #33 · `add-confession-guide`**
- Added an **App Update Checker** that runs on launch — fetches the current version from the App Store via the iTunes lookup API and shows a dismissible alert if a newer version is available
- Added a **Sunday School** tile to the Church tab — tapping it shows information about the Sunday school servants and opens the external Sunday school website with a confirmation dialog
- Fixed an appearance mode key mismatch where the `preferredColorScheme` modifier in `ContentView` conflicted with the `appearanceMode`-based color scheme set in `AppApp.swift` — dark/light/system mode now applies correctly on all screens
- Removed dead `ThemeSettingsView` code that was no longer in use

---

## Confession Guide & Kids Confession Guide
**`fix/confessions`**
- Added a **Confession Guide** page to the Personal tab — a read-only spiritual self-examination guide with four sections: Prayer, Fasting, Giving Alms, and Communion & Confession
- Added a **Kids Confession Guide** page to the Personal tab — a child-friendly version of the guide
- Each section contains numbered questions with indented sub-questions and optional nested follow-ups
- Both guides accessible via new tiles in the Personal tab grid

---

## Diocese Q&A Fixes, Caching & Confession Reminders
**PR #28 · `add-readme`**
- Fixed Diocese Q&A scraper: questions with inline HTML tags (e.g. italic text) in their titles were silently dropped — now all questions appear correctly
- Fixed question detail page: answer text was empty or incomplete when a `<br />` appeared inside the question or when answers spanned multiple paragraphs
- Fixed search: wrong URL parameter caused zero results to be returned
- Added Cloudflare edge caching (24 hours) for categories and question lists — the category grid now loads instantly instead of making 26 network requests on every visit
- Added on-device caching for categories so the grid appears immediately on repeat app launches with a silent background refresh
- Added local notification reminder 1 hour before a booked confession appointment; notification is cancelled automatically if the booking is cancelled
- Resources admin panel now supports separate iOS (App Store) and Android (Play Store) URLs per resource
- Removed "MP3 · Google Drive" subtitle from the sermon audio button
- Added XCTest integration tests for the Diocese Q&A feature covering categories, question lists, inline HTML stripping, answer paragraphs, and search

---

## Diocese Q&A, Confessions Refactor & UI Polish
**PR #24 · `feature/diocese-qa-ui-improvements`**
- Added a **Diocese Q&A** page — browse theological questions by category or search across answers from HE Metropolitan Youssef of the southern diocese
- Refactored Confessions: extracted shared helpers, added a proper `ConfessionSlot` initializer, and added a `RecurringSchedule` model
- All home screen grid tiles now have colored rounded icon backgrounds for visual distinction
- Loading screen label updated from "COC" to "Coptic Orthodox Church"
- Media and Personal tabs cleaned up to use standard navigation titles instead of inline headers
- Onboarding updated with improved descriptions and new pages for Confessions and Diocese Q&A

---

## Home Screen Widget
**PR #22 · `feature/home-screen-widget`**
- Added a WidgetKit extension showing the next upcoming church event on the iOS home screen
- Supports small and medium widget sizes — displays event name, date/time, and location
- Widget updates automatically whenever the church calendar refreshes in the app
- Uses a shared App Group so the main app and widget share calendar data securely

---

## Code Cleanup & Bug Fixes
**PRs #17–20**
- Added `DriveFile.streamURL` and `nameWithoutExtension` computed properties — removed 3 duplicate Google Drive URL constructions across the app
- Cached sermon audio lookup as `@State` instead of recomputing on every list render
- Added image caching to announcement attachments so images are not re-downloaded on reappear
- Fixed `onChange` iOS 16 compatibility (two-parameter form requires iOS 17+)
- Fixed `DriveFile` missing `Equatable` conformance required by `onChange`

---

## Sermon MP3 Audio & Download
**PR #15 · `ui-changes`**
- Sermon detail screen now shows a **Listen as Audio** card when a matching MP3 exists in Google Drive (matched by sermon title)
- Added a **Download MP3** button with a live progress bar — on completion the iOS share sheet opens so the user can save the file to the Files app, AirDrop it, etc.
- Added `Config.sermonsFolder` constant pointing to the Google Drive sermon folder

---

## Announcements Improvements
**PR #14 · `ui-changes`**
- Images attached to announcements are now stored as compressed base64 directly in Firestore — no Firebase Storage plan required
- Removed PDF attachment option from the Send Announcement screen
- Tapping an announcement image now opens a full-screen viewer with pinch-to-zoom and drag-to-dismiss

---

## Confessions Feature
**PR #13 · `feature/confessions`**
- Users can now cancel their own confession booking from within the app

**PR #12 · `feature/confessions`**
- Added a full Confessions scheduling feature — browse available slots and book a time with the priest
- Added confession icon/image asset
- Admin can manage confession slots and recurring schedules from the notification admin panel

---

## Personal Notes
**PR #11 · `feature/personal-notes`**
- Added a Personal Notes page where users can write and save private notes within the app
- Updated onboarding flow to introduce the new Notes feature

---

## Onboarding Screen
**PR #10 · `feature/onboarding`**
- Added an onboarding screen that displays automatically on first launch after an app update
- Updated ContentView to trigger onboarding at the right time

---

## Announcement Attachments
**PR #9 · `feature/announcement-attachments`**
- Admins can attach images or PDFs when sending announcements
- Attachments appear inline in the Announcements list view

---

## Offline Banner Fix
**PR #8 · `fix/duplicate-offline-banner`**
- Fixed a bug where the offline/no-connection banner appeared twice on screen

**PR #7 · `feature/offline-banner-fix`**
- Resolved duplicate declarations and merge conflicts from the offline banner feature
- Restored missing Combine imports and applied code cleanup

---

## Diocese Website Link
**PR #6 · `feature/add-dioceses-website`**
- Moved `NetworkMonitor` and `OfflineBanner` into `ContentView` to fix scope errors

**PR #4 · `feature/add-dioceses-website`**
- Added a link to the Coptic Diocese website on the Socials and About pages

---

## Offline / Network Banner
**PR #5 · `feature/offline-banner-fix`**
- Fixed offline banner not appearing correctly on iPad

- Added a network monitor that displays an offline banner on the home screen when there is no internet connection

---

## Audio & Calendar Enhancements
**PR #3 · `feature/ui-updates`**
- Added previous/next track navigation in the audio player
- Added a sleep timer to the audio player
- Resources list is now dynamic (loaded from Firestore)
- Added an upcoming event banner on the home screen pulled from Google Calendar

---

## Socials Page
**PR #2 · `feature/socials-page`**
- Added a Socials page with links to the church's social media accounts

---

## Hymns Search
**PR #1 · `feature/search-hymns`**
- Added a search bar to the Hymns page to filter hymns by name

---

## Initial Features (Pre-PR)
- Initial app launch with core navigation grid
- Church calendar with Coptic date support
- Sermon/hymn playback via Google Drive and YouTube
- New member registration form
- Prayer and Bible reminder notifications
- App font size, theme, and appearance settings
