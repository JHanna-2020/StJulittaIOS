import SwiftUI

private struct OnboardingPage {
    let image: String
    let isSystemImage: Bool
    let title: String
    let description: String
    let color: Color
    let tab: String?          // nil for the welcome page
    let tabIcon: String?      // SF Symbol for the tab
}

private let onboardingPages: [OnboardingPage] = [
    OnboardingPage(image: "cross",         isSystemImage: false, title: "Welcome to the St. Julitta Pearland App",  description: "Your digital home for St. Julitta Coptic Orthodox Church in Pearland, TX.",                                   color: .accentColor, tab: nil,        tabIcon: nil),
    OnboardingPage(image: "announcements", isSystemImage: false, title: "Announcements",            description: "Stay up to date with the latest news from the church, including image and PDF attachments.",                              color: .blue,        tab: "Church",   tabIcon: "building.columns"),
    OnboardingPage(image: "cal",           isSystemImage: false, title: "Church Calendar",          description: "View upcoming services, Coptic feasts, and church events organized by month.",                                           color: .orange,      tab: "Church",   tabIcon: "building.columns"),
    OnboardingPage(image: "nc",            isSystemImage: false, title: "New Members",              description: "New to St. Julitta? Fill out the new member form to get connected with Fr. Reweis and the community.",                   color: .teal,        tab: "Church",   tabIcon: "building.columns"),
    OnboardingPage(image: "com",           isSystemImage: false, title: "Signal Group",             description: "Join the church Signal group to receive announcements and stay connected with other members.",                            color: .green,       tab: "Church",   tabIcon: "building.columns"),
    OnboardingPage(image: "coc",           isSystemImage: false, title: "About",                    description: "Learn about St. Julitta Coptic Orthodox Church, our priest, and the Coptic Orthodox Diocese of the Southern United States.", color: .indigo,      tab: "Church",   tabIcon: "building.columns"),
    OnboardingPage(image: "donation",      isSystemImage: false, title: "Donation",                 description: "Support the church and its ministries with a one-time or recurring donation.",                                           color: .pink,        tab: "Church",   tabIcon: "building.columns"),
    OnboardingPage(image: "confession",    isSystemImage: false, title: "Confessions",              description: "Request a confession appointment with Fr. Reweis and manage your scheduled bookings from the app.",                       color: .indigo,      tab: "Church",   tabIcon: "building.columns"),
OnboardingPage(image: "sermons",       isSystemImage: false, title: "Recordings",              description: "Watch and listen to Sunday sermons, Bible studies, and Orthodox Faith class recordings.",                                 color: .red,         tab: "Media",    tabIcon: "music.note.list"),
    OnboardingPage(image: "hymns",         isSystemImage: false, title: "Hymns Corner",            description: "Browse Coptic hymns — listen to audio recordings, view sheet music PDFs, or follow along on the web.",                   color: .purple,      tab: "Media",    tabIcon: "music.note.list"),
    OnboardingPage(image: "apps",          isSystemImage: false, title: "Resources",               description: "Access a curated collection of spiritual apps, websites, and tools to support your faith journey.",                       color: .cyan,        tab: "Media",    tabIcon: "music.note.list"),
    OnboardingPage(image: "socials",       isSystemImage: false, title: "Socials",                 description: "Follow St. Julitta on YouTube, Facebook, and Instagram, or visit our website.",                                          color: .blue,        tab: "Media",    tabIcon: "music.note.list"),
    OnboardingPage(image: "prayer",        isSystemImage: false, title: "Reminders",               description: "Set personal reminders for the Agpeya hours and daily prayers to stay consistent in your spiritual routine.",             color: .green,       tab: "Personal", tabIcon: "person.crop.circle"),
    OnboardingPage(image: "notes_icon",    isSystemImage: false, title: "Notes",                   description: "Write and save personal notes — sermon reflections, scripture thoughts, or anything on your heart.",                      color: .yellow,      tab: "Personal", tabIcon: "person.crop.circle"),
    OnboardingPage(image: "list.bullet.clipboard", isSystemImage: true, title: "Confession Guide",  description: "Prepare for confession with a detailed self-examination guide covering prayer, fasting, relationships, and more.",           color: .mint,        tab: "Personal", tabIcon: "person.crop.circle"),
    OnboardingPage(image: "star.fill",     isSystemImage: true,  title: "Kids Confession Guide",    description: "A child-friendly confession guide to help kids examine their hearts before meeting with the priest.",                        color: Color(red: 0.95, green: 0.65, blue: 0.10), tab: "Personal", tabIcon: "person.crop.circle"),
    OnboardingPage(image: "settings",      isSystemImage: false, title: "Settings",                description: "Adjust your font size, choose a theme, and manage notification preferences.",                                             color: .gray,        tab: "Settings", tabIcon: "gearshape"),
]   

struct OnboardingView: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16
    @Binding var isPresented: Bool
    @State private var currentPage = 0

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                TabView(selection: $currentPage) {
                    ForEach(Array(onboardingPages.enumerated()), id: \.offset) { index, page in
                        OnboardingPageView(page: page, fontSize: appFontSize)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 8) {
                    ForEach(0..<onboardingPages.count, id: \.self) { index in
                        Circle()
                            .fill(index == currentPage ? Color.accentColor : Color(.systemGray4))
                            .frame(
                                width: index == currentPage ? 10 : 7,
                                height: index == currentPage ? 10 : 7
                            )
                            .animation(.spring(), value: currentPage)
                    }
                }
                .padding(.top, 16)

                VStack(spacing: 12) {
                    if currentPage < onboardingPages.count - 1 {
                        Button {
                            withAnimation { currentPage += 1 }
                        } label: {
                            Text("Next")
                                .font(.system(size: appFontSize, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(Color.accentColor)
                                .foregroundColor(.white)
                                .cornerRadius(14)
                        }

                        Button { dismiss() } label: {
                            Text("Skip")
                                .font(.system(size: appFontSize - 1))
                                .foregroundColor(.secondary)
                        }
                    } else {
                        Button { dismiss() } label: {
                            Text("Get Started")
                                .font(.system(size: appFontSize, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(Color.accentColor)
                                .foregroundColor(.white)
                                .cornerRadius(14)
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 24)
                .padding(.bottom, 40)
            }
        }
    }

    private func dismiss() {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        UserDefaults.standard.set(version, forKey: "lastOnboardedVersion")
        isPresented = false
    }
}

private struct OnboardingPageView: View {
    let page: OnboardingPage
    let fontSize: Double

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle()
                    .fill(page.color.opacity(0.12))
                    .frame(width: 150, height: 150)
                if page.isSystemImage {
                    Image(systemName: page.image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 64)
                        .foregroundColor(page.color)
                } else {
                    Image(page.image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 84, height: 84)
                }
            }

            VStack(spacing: 12) {
                if let tab = page.tab, let tabIcon = page.tabIcon {
                    HStack(spacing: 5) {
                        Image(systemName: tabIcon)
                            .font(.system(size: fontSize - 3, weight: .semibold))
                        Text(tab)
                            .font(.system(size: fontSize - 3, weight: .semibold))
                    }
                    .foregroundColor(page.color)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(page.color.opacity(0.12))
                    .cornerRadius(20)
                }

                Text(page.title)
                    .font(.system(size: fontSize + 10, weight: .bold))
                    .multilineTextAlignment(.center)

                Text(page.description)
                    .font(.system(size: fontSize))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 8)
            }

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 32)
    }
}
