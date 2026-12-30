import SwiftUI
import UIKit
import Network
import Combine

struct AppViewController: View {
    @State private var showLoading = true
    @State private var showOnboarding = false
    @State private var showUpdateAlert = false
    @State private var appStoreURL: URL? = nil

    private func prepareApp() async {
        await withTaskGroup(of: Void.self) { group in
            let imageNames = ["nc", "cal", "sermons", "hymns", "com", "coc", "apps", "settings", "donation", "announcements"]
            for name in imageNames {
                group.addTask { _ = UIImage(named: name) }
            }
        }
    }

    /// Runs after the app is on screen, so a slow network never holds up launch.
    private func checkForUpdate() async {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        if let result = await AppUpdateChecker.checkForUpdate(bundleID: "com.StJulittaPearland.app"), AppUpdateChecker.isUpdateAvailable(current: currentVersion, latest: result.storeVersion) {
            appStoreURL = result.storeURL
        }
    }

    private func checkOnboarding() {
        let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let seen = UserDefaults.standard.string(forKey: "lastOnboardedVersion") ?? ""
        if seen != current {
            showOnboarding = true
        }
    }

    var body: some View {
        ZStack {
            if showLoading {
                LoadingScreen()
                    .onAppear {
                        guard showLoading else { return }
                        Task {
                            await prepareApp()
                            showLoading = false
                            checkOnboarding()
                            await checkForUpdate()
                            if appStoreURL != nil && !showOnboarding {
                                showUpdateAlert = true
                            }
                        }
                    }
            } else {
                ContentView()
                    .fullScreenCover(isPresented: $showOnboarding) {
                        OnboardingView(isPresented: $showOnboarding)
                    }
            }
        }
        .animation(.easeInOut(duration: 0.5), value: showLoading)
        .alert("Update Available", isPresented: $showUpdateAlert) {
            Button("Update Now") {
                if let url = appStoreURL { UIApplication.shared.open(url) }
            }
            Button("Later", role: .cancel) { }
        } message: {
            Text("A new version of St. Julitta Pearland is available on the App Store with the latest features and improvements.")
        }
    }
}

struct LoadingScreen: View {
    @AppStorage("appFontSize") var appFontSize: Double = 16

    var body: some View {
        ZStack {
            Color.black

            LinearGradient(
                gradient: Gradient(colors: [Color.black.opacity(0.6), Color.black.opacity(0.3)]),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Image("img")
                .resizable()
                .scaledToFill()
                .opacity(0.25)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                Spacer()

                Text("Welcome to St. Julitta")
                    .foregroundColor(.white)
                    .font(.system(size: appFontSize + 14, weight: .bold))
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.8), radius: 4, x: 2, y: 2)

                Image("cross")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120)
                    .padding(.vertical, 10)

                Text("Coptic Orthodox Church")
                    .foregroundColor(.white)
                    .font(.system(size: appFontSize + 4, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.8), radius: 4, x: 2, y: 2)

                Spacer()

                VStack(spacing: 10) {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                        .scaleEffect(1.4)

                    Text("Loading...")
                        .foregroundColor(.white.opacity(0.9))
                        .font(.system(size: appFontSize))
                }
                .padding(.bottom, 40)
            }
            .padding()
        }
    }
}

struct GridItemView: View {
    let image: String
    let title: String
    let fontSize: Double
    var isSystemImage: Bool = false
    var iconColor: Color = .accentColor

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(iconColor.opacity(0.13))
                    .frame(width: 80, height: 80)
                if isSystemImage {
                    Image(systemName: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 38, height: 38)
                        .foregroundColor(iconColor)
                } else {
                    Image(image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 58, height: 58)
                }
            }

            Text(title)
                .font(.system(size: fontSize - 1, weight: .medium))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .frame(height: 145)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.07), radius: 6, x: 0, y: 2)
    }
}

// MARK: - Shared Tab Header

private struct TabHeader: View {
    @AppStorage("appFontSize") var appFontSize: Double = 16
    var compact: Bool = false

    var body: some View {
        VStack(spacing: compact ? 4 : 6) {
            Image("img")
                .resizable()
                .scaledToFill()
                .frame(
                    width: compact ? 72 : 147,
                    height: compact ? 72 : 147
                )
                .clipShape(compact ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 20)))
                .overlay(
                    Group {
                        if compact {
                            Circle().stroke(Color.red, lineWidth: 1)
                        } else {
                            RoundedRectangle(cornerRadius: 20).stroke(Color.red, lineWidth: 1.5)
                        }
                    }
                )
                .shadow(color: .black.opacity(0.2), radius: compact ? 4 : 10, x: 0, y: compact ? 2 : 5)
                .padding(.bottom, compact ? 4 : 8)

            Text("St. Julitta")
                .font(.system(size: compact ? appFontSize + 4 : appFontSize + 14, weight: .bold))
                .foregroundColor(.primary)
            Text("Coptic Orthodox Church")
                .font(.system(size: compact ? appFontSize - 2 : appFontSize + 2, weight: .regular))
                .foregroundColor(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(.top, compact ? 12 : 20)
    }
}

// MARK: - ContentView (Tab Root)

struct ContentView: View {
    @StateObject private var notificationStore = NotificationStore()
    @StateObject private var networkMonitor = NetworkMonitor()
    @ObservedObject private var router = AppRouter.shared

    private var tabs: some View {
        TabView(selection: $router.selectedTab) {
            ChurchTabView()
                .environmentObject(notificationStore)
                .tabItem { Label("Church", systemImage: "building.columns") }
                .tag(AppRouter.Tab.church)
            MediaTabView()
                .tabItem { Label("Media", systemImage: "music.note.list") }
                .tag(AppRouter.Tab.media)
            PersonalTabView()
                .tabItem { Label("Personal", systemImage: "person.crop.circle") }
                .tag(AppRouter.Tab.personal)
            SettingsTabView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(AppRouter.Tab.settings)
        }
    }

    @ViewBuilder
    private var adaptiveTabs: some View {
        if #available(iOS 27.0, *) {
            tabs.defaultTabBarPlacement(.sidebar)
        } else {
            tabs
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            adaptiveTabs

            if networkMonitor.isOffline {
                OfflineBanner()
            }
        }
    }
}

// MARK: - Church Tab

private struct ChurchTabView: View {
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @State private var showUI = false
    @State private var showMapsSheet = false
    @State private var showCopiedToast = false
    @EnvironmentObject var notificationStore: NotificationStore
    @StateObject private var calendarService = CalendarService()
    @StateObject private var liveService = LiveStreamService()
    @ObservedObject private var router = AppRouter.shared

    private var nextEvent: CalendarEvent? {
        let now = Date()
        return calendarService.events
            .compactMap { event -> (CalendarEvent, Date)? in
                guard let date = event.start.parsedDateTime else { return nil }
                return (event, date)
            }
            .filter { $0.1 > now }
            .min(by: { $0.1 < $1.1 })?
            .0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    TabHeader()

                    if showUI {
                        if let videoId = liveService.liveVideoId {
                            NavigationLink(destination: LiveStreamView(videoId: videoId)) {
                                LiveNowBanner(fontSize: appFontSize)
                            }
                            .buttonStyle(.plain)
                        }

                        if let event = nextEvent {
                            NavigationLink(destination: ChurchCalendar(initialEvent: event)) {
                                UpcomingEventBanner(event: event, fontSize: appFontSize)
                            }
                            .buttonStyle(.plain)
                        }

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 150), spacing: 16)],
                            spacing: 16
                        ) {
                            NavigationLink { Announcements().environmentObject(notificationStore) } label: {
                                ZStack(alignment: .topTrailing) {
                                    GridItemView(image: "announcements", title: "Announcements", fontSize: appFontSize, iconColor: .orange)
                                    if notificationStore.unreadCount > 0 {
                                        Text("\(notificationStore.unreadCount)")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(.white)
                                            .padding(5)
                                            .background(Color.red)
                                            .clipShape(Circle())
                                            .offset(x: 6, y: -6)
                                    }
                                }
                            }
                            NavigationLink { ChurchCalendar() } label: {
                                GridItemView(image: "cal", title: "Church Calendar", fontSize: appFontSize, iconColor: .blue)
                            }
                            NavigationLink { SundaySchool() } label: {
                                GridItemView(image: "sds", title: "Sunday School", fontSize: appFontSize, iconColor: .cyan)
                            }
                            NavigationLink { SignalGroup() } label: {
                                GridItemView(image: "com", title: "Signal Group", fontSize: appFontSize, iconColor: .teal)
                            }
                            NavigationLink { About() } label: {
                                GridItemView(image: "coc", title: "About", fontSize: appFontSize, iconColor: .purple)
                            }
                            NavigationLink { Donation() } label: {
                                GridItemView(image: "donation", title: "Donation", fontSize: appFontSize, iconColor: .yellow)
                            }
                            NavigationLink { ConfessionHubView() } label: {
                                GridItemView(image: "confession", title: "Confession", fontSize: appFontSize, iconColor: .indigo)
                            }
                            NavigationLink { NewComersForm() } label: {
                                GridItemView(image: "nc", title: "New Members", fontSize: appFontSize, iconColor: .green)
                            }
                            NavigationLink { Newsletters() } label: {
                                GridItemView(image: "newspaper.fill", title: "Newsletters", fontSize: appFontSize, isSystemImage: true, iconColor: .pink)
                            }
                        }
                        .padding(.bottom, 16)
                    }

                    Button {
                        showMapsSheet = true
                    } label: {
                        (
                            Text("Service Location: ")
                                .foregroundColor(.primary)
                            +
                            Text("2539 Zapalac Rd, Pearland, TX 77581")
                                .foregroundColor(Color(UIColor.systemBlue))
                                .underline()
                        )
                        .font(.system(size: appFontSize - 2))
                        .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
                    .confirmationDialog("Get Directions", isPresented: $showMapsSheet, titleVisibility: .visible) {
                        Button("Apple Maps") {
                            let query = "2539+Zapalac+Rd,+Pearland,+TX+77581"
                            if let url = URL(string: "maps://?address=\(query)") {
                                UIApplication.shared.open(url)
                            }
                        }
                        Button("Google Maps") {
                            let query = "2539+Zapalac+Rd,+Pearland,+TX+77581"
                            if let url = URL(string: "https://maps.google.com/?q=\(query)") {
                                UIApplication.shared.open(url)
                            }
                        }
                        Button("Copy Address") {
                            UIPasteboard.general.string = "2539 Zapalac Rd, Pearland, TX 77581"
                            showCopiedToast = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                showCopiedToast = false
                            }
                        }
                        Button("Cancel", role: .cancel) {}
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .background(Color(.systemGroupedBackground))
            .overlay(alignment: .bottom) {
                if showCopiedToast {
                    Text("Address copied to clipboard")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color(.secondarySystemGroupedBackground))
                        .cornerRadius(16)
                        .shadow(color: .black.opacity(0.07), radius: 6, x: 0, y: 2)
                        .padding(.bottom, 32)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                        .animation(.easeInOut(duration: 0.3), value: showCopiedToast)
                }
            }
            .navigationDestination(isPresented: $router.showAnnouncements) {
                Announcements().environmentObject(notificationStore)
            }
            .onAppear {
                notificationStore.startListening()
                calendarService.fetchEvents()
                liveService.startPolling()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    showUI = true
                }
            }
            .onDisappear {
                liveService.stopPolling()
            }
        }
    }
}

// MARK: - Live Now Banner

private struct LiveNowBanner: View {
    let fontSize: Double
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color.red)
                .frame(width: 10, height: 10)
                .scaleEffect(pulse ? 1.4 : 1.0)
                .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: pulse)
                .onAppear { pulse = true }

            VStack(alignment: .leading, spacing: 2) {
                Text("LIVE NOW")
                    .font(.system(size: fontSize - 3, weight: .bold))
                    .foregroundColor(.red)
                Text("St. Julitta — Live Service")
                    .font(.system(size: fontSize - 1, weight: .medium))
                    .foregroundColor(.primary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(Color(.tertiaryLabel))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.red.opacity(0.08))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.red.opacity(0.3), lineWidth: 1))
    }
}

// MARK: - Upcoming Event Banner

private struct UpcomingEventBanner: View {
    let event: CalendarEvent
    let fontSize: Double

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "calendar")
                .foregroundColor(.accentColor)
                .font(.system(size: fontSize))
            VStack(alignment: .leading, spacing: 2) {
                Text("Next Event")
                    .font(.system(size: fontSize - 3, weight: .semibold))
                    .foregroundColor(.secondary)
                Text("\(event.summary ?? "Event")  ·  \(formattedDate(event.start))")
                    .font(.system(size: fontSize - 1, weight: .medium))
                    .foregroundColor(.primary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(Color(.tertiaryLabel))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 2)
    }

    private func formattedDate(_ eventDate: CalendarEvent.EventDate) -> String {
        if let date = eventDate.parsedDateTime {
            let f = DateFormatter()
            f.dateFormat = "MMM d, h:mm a"
            return f.string(from: date)
        }
        return eventDate.date ?? ""
    }
}

// MARK: - Media Tab

private struct MediaTabView: View {
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @State private var showUI = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    if showUI {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 150), spacing: 16)],
                            spacing: 16
                        ) {
                            NavigationLink { Recordings() } label: {
                                GridItemView(image: "sermons", title: "Recordings", fontSize: appFontSize, iconColor: .orange)
                            }
                            NavigationLink { Hymns() } label: {
                                GridItemView(image: "hymns", title: "Hymns Corner", fontSize: appFontSize, iconColor: .pink)
                            }
                            NavigationLink { ResourcesView() } label: {
                                GridItemView(image: "apps", title: "Resources", fontSize: appFontSize, iconColor: .teal)
                            }
                            NavigationLink { Socials() } label: {
                                GridItemView(image: "socials", title: "Socials", fontSize: appFontSize, iconColor: .blue)
                            }
                        }
                        .padding(.bottom, 32)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }
            .scrollIndicators(.hidden)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Media")
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { showUI = true }
            }
        }
    }
}

// MARK: - Personal Tab

private struct PersonalTabView: View {
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @State private var showUI = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    if showUI {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 150), spacing: 16)],
                            spacing: 16
                        ) {
                            NavigationLink { RemindersView() } label: {
                                GridItemView(image: "prayer", title: "Reminders", fontSize: appFontSize, iconColor: .orange)
                            }
                            NavigationLink { PersonalNotesView() } label: {
                                GridItemView(image: "notes_icon", title: "Notes", fontSize: appFontSize, isSystemImage: false, iconColor: .yellow)
                            }
                        }
                        .padding(.bottom, 32)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }
            .scrollIndicators(.hidden)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Personal")
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { showUI = true }
            }
        }
    }
}

// MARK: - Settings Tab

private struct SettingsTabView: View {
    var body: some View {
        NavigationStack {
            AppSettingsView()
        }
    }
}


// MARK: - Live Stream View

struct LiveStreamView: View {
    let videoId: String
    @AppStorage("appFontSize") var appFontSize: Double = 16

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                YouTubePlayerView(videoID: videoId)
                    .frame(height: 220)
                    .cornerRadius(12)

                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                    Text("LIVE")
                        .font(.system(size: appFontSize - 2, weight: .bold))
                        .foregroundColor(.red)
                }

                Text("St. Julitta — Live Service")
                    .font(.system(size: appFontSize + 2, weight: .semibold))

                Button("Watch on YouTube") {
                    if let url = URL(string: "https://www.youtube.com/watch?v=\(videoId)") {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .navigationTitle("Live Stream")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    AppViewController()
}
