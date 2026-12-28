import Combine
import FirebaseFirestore
import SwiftUI
import UIKit

// MARK: - Color helper

extension Color {
    static func named(_ name: String) -> Color {
        switch name {
        case "teal": return .teal
        case "pink": return .pink
        case "blue": return .blue
        case "green": return .green
        case "orange": return .orange
        case "purple": return .purple
        case "red": return .red
        case "indigo": return .indigo
        case "cyan": return .cyan
        default: return .accentColor
        }
    }
}

// MARK: - Data Model

struct DiocesanEvent: Identifiable {
    let id = UUID()
    let firestoreId: String?
    let title: String
    let theme: String?
    let verse: String?
    let verseRef: String?
    let dates: String
    let venueName: String
    let venueAddress: String
    let who: String
    let cost: String?
    let registrationWindow: String?
    let registrationURL: String?
    let contactPhone: String?
    let accentColor: Color
    let icon: String
    let imageName: String?  // asset catalog name (static events)
    let flyerURL: String?  // base64 data URL or remote URL (dynamic events)
}

// MARK: - Firestore store

class CampStore: ObservableObject {
    @Published var camps: [DiocesanEvent] = []
    private var listener: ListenerRegistration?

    deinit { listener?.remove() }

    func load() {
        guard listener == nil else { return }
        listener = Firestore.firestore()
            .collection("diocesanCamps")
            .order(by: "createdAt", descending: false)
            .addSnapshotListener { [weak self] snapshot, _ in
                guard let snapshot else { return }
                let camps = snapshot.documents.compactMap { Self.parse($0) }
                DispatchQueue.main.async {
                    self?.camps = camps
                }
            }
    }

    func delete(firestoreId: String) {
        Firestore.firestore().collection("diocesanCamps").document(firestoreId).delete()
    }

    private static func parse(_ doc: QueryDocumentSnapshot) -> DiocesanEvent? {
        let d = doc.data()
        guard let title = d["title"] as? String,
            let dates = d["dates"] as? String,
            let venueName = d["venueName"] as? String,
            let venueAddress = d["venueAddress"] as? String,
            let who = d["who"] as? String
        else { return nil }

        return DiocesanEvent(
            firestoreId: doc.documentID,
            title: title,
            theme: d["theme"] as? String,
            verse: d["verse"] as? String,
            verseRef: d["verseRef"] as? String,
            dates: dates,
            venueName: venueName,
            venueAddress: venueAddress,
            who: who,
            cost: d["cost"] as? String,
            registrationWindow: d["registrationWindow"] as? String,
            registrationURL: d["registrationURL"] as? String,
            contactPhone: d["contactPhone"] as? String,
            accentColor: .named(d["accentColor"] as? String ?? "blue"),
            icon: "tent.fill",
            imageName: nil,
            flyerURL: d["flyerImageData"] as? String
        )
    }
}

// MARK: - Static events

private let staticDiocesanEvents: [DiocesanEvent] = [
    DiocesanEvent(
        firestoreId: nil,
        title: "HS Girls Summer Camp",
        theme: nil,
        verse: nil,
        verseRef: nil,
        dates: "July 3–5, 2026",
        venueName: "Jordan Ranch Retreat Center",
        venueAddress: "2123 FM 2238, Schulenburg, TX 78956",
        who: "High School Girls — Houston, Austin & San Antonio",
        cost: nil,
        registrationWindow: nil,
        registrationURL: "https://www.zeffy.com/en-US/ticketing/high-school-girls-camp",
        contactPhone: nil,
        accentColor: .teal,
        icon: "sun.max.fill",
        imageName: "camp-hs-girls",
        flyerURL: nil
    ),
    DiocesanEvent(
        firestoreId: nil,
        title: "Built Different",
        theme: "2026 Girls Middle School Summer Camp",
        verse:
            "For we are His workmanship, created in Christ Jesus for good works, which God prepared beforehand that we should walk in them.",
        verseRef: "Ephesians 2:10",
        dates: "July 18–20, 2026",
        venueName: "Jordan Ranch Retreat Center",
        venueAddress: "2123 FM 2238, Schulenburg, TX 78965",
        who: "MS Girls who completed 6th–8th grade",
        cost: "$220 (no refund after June 12th)",
        registrationWindow: "April 26 @ 5 PM – June 12 @ Midnight",
        registrationURL:
            "https://www.zeffy.com/en-US/ticketing/ms-girls-2026-texas-summer-camp-kids-registration",
        contactPhone: nil,
        accentColor: .pink,
        icon: "star.fill",
        imageName: "camp-ms-girls",
        flyerURL: nil
    ),
    DiocesanEvent(
        firestoreId: nil,
        title: "Marked Safe",
        theme: "2026 Middle School Boys Summer Camp",
        verse:
            "Be watchful, stand firm in the faith, act like men, be strong. Let all that you do be done with love.",
        verseRef: "1 Corinthians 16:13–14",
        dates: "July 31 – August 2, 2026",
        venueName: "Camp Cho-Yeh",
        venueAddress: "84 Wimberly Ln, Huntsville, TX 77320",
        who: "MS Boys who completed 6th–8th grade",
        cost: "$210",
        registrationWindow: "June 1 @ 7 PM – June 22 @ Midnight",
        registrationURL:
            "https://www.zeffy.com/en-us/ticketing/2026-middle-school-boys-summer-camp",
        contactPhone: "(832) 265-3795",
        accentColor: .blue,
        icon: "checkmark.shield.fill",
        imageName: "camp-ms-boys",
        flyerURL: nil
    ),
    
]

// MARK: - Main View

struct MetropolisEvents: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16
    @StateObject private var campStore = CampStore()

    private var allEvents: [DiocesanEvent] { staticDiocesanEvents + campStore.camps }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                LazyVStack(spacing: 16) {
                    ForEach(allEvents) { event in
                        EventCard(event: event, fontSize: appFontSize)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Diocese Events")
        .navigationBarTitleDisplayMode(.large)
        .onAppear { campStore.load() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image("diocese-logo")
                .resizable()
                .scaledToFit()
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("Coptic Orthodox Diocese")
                    .font(.system(size: appFontSize - 1, weight: .semibold))
                    .foregroundColor(.secondary)
                Text("of the Southern United States")
                    .font(.system(size: appFontSize - 2))
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 12)
        .padding(.bottom, 4)
    }
}

// MARK: - Event Card

struct EventCard: View {
    let event: DiocesanEvent
    let fontSize: Double
    @State private var expanded = false
    @State private var pendingURL: URL? = nil
    @State private var showMapsSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardHeader
            if expanded {
                Divider().padding(.horizontal, 16)
                cardBody
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.07), radius: 6, x: 0, y: 2)
        .animation(.easeInOut(duration: 0.25), value: expanded)
        .confirmationDialog(
            "Open in Safari?",
            isPresented: Binding(
                get: { pendingURL != nil },
                set: { if !$0 { pendingURL = nil } }
            ), titleVisibility: .visible
        ) {
            Button("Open") {
                if let url = pendingURL { UIApplication.shared.open(url) }
                pendingURL = nil
            }
            Button("Cancel", role: .cancel) { pendingURL = nil }
        }
    }

    private var cardHeader: some View {
        Button {
            expanded.toggle()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(event.accentColor.opacity(0.15))
                        .frame(width: 46, height: 46)
                    Image(systemName: event.icon)
                        .font(.system(size: 22))
                        .foregroundColor(event.accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(event.title)
                        .font(.system(size: fontSize, weight: .bold))
                        .foregroundColor(.primary)
                    if let theme = event.theme {
                        Text(theme)
                            .font(.system(size: fontSize - 3))
                            .foregroundColor(.secondary)
                    }
                    Text(event.dates)
                        .font(.system(size: fontSize - 2, weight: .medium))
                        .foregroundColor(event.accentColor)
                }

                Spacer()

                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.blue.opacity(0.12))
                        .frame(width: 32, height: 32)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.blue)
                }
            }
            .padding(16)
        }
        .buttonStyle(.plain)
    }

    private var cardBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let verse = event.verse, let ref = event.verseRef {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\u{201C}\(verse)\u{201D}")
                        .font(.system(size: fontSize - 2, weight: .light))
                        .italic()
                        .foregroundColor(.primary)
                    Text("— \(ref)")
                        .font(.system(size: fontSize - 3, weight: .medium))
                        .foregroundColor(event.accentColor)
                }
                .padding(12)
                .background(event.accentColor.opacity(0.07))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            infoRow(icon: "person.2.fill", label: "Who", value: event.who)

            Button {
                showMapsSheet = true
            } label: {
                infoRow(
                    icon: "mappin.and.ellipse", label: "Where",
                    value: "\(event.venueName)\n\(event.venueAddress)", tappable: true)
            }
            .buttonStyle(.plain)
            .confirmationDialog(
                "Get Directions", isPresented: $showMapsSheet, titleVisibility: .visible
            ) {
                Button("Apple Maps") {
                    let q =
                        event.venueAddress.addingPercentEncoding(
                            withAllowedCharacters: .urlQueryAllowed) ?? ""
                    if let url = URL(string: "maps://?address=\(q)") {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Google Maps") {
                    let q =
                        event.venueAddress.addingPercentEncoding(
                            withAllowedCharacters: .urlQueryAllowed) ?? ""
                    if let url = URL(string: "https://maps.google.com/?q=\(q)") {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            }

            if let cost = event.cost {
                infoRow(icon: "dollarsign.circle.fill", label: "Cost", value: cost)
            }
            if let reg = event.registrationWindow {
                infoRow(icon: "calendar.badge.clock", label: "Registration", value: reg)
            }
            if let phone = event.contactPhone {
                Button {
                    let digits = phone.filter(\.isNumber)
                    if (7...15).contains(digits.count), let url = URL(string: "tel:\(digits)") { UIApplication.shared.open(url) }
                } label: {
                    infoRow(icon: "phone.fill", label: "Contact", value: phone)
                }
                .buttonStyle(.plain)
            }

            if let urlStr = event.registrationURL, let url = URL(string: urlStr), url.isSafeExternalLink {
                Button {
                    pendingURL = url
                } label: {
                    HStack {
                        Spacer()
                        Label("Register Now", systemImage: "arrow.up.right.circle.fill")
                            .font(.system(size: fontSize - 1, weight: .semibold))
                            .foregroundColor(.white)
                        Spacer()
                    }
                    .padding(.vertical, 12)
                    .background(event.accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }

            flyerView
        }
        .padding(16)
    }

    @ViewBuilder
    private var flyerView: some View {
        if let name = event.imageName {
            Image(name)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 10))
        } else if let urlStr = event.flyerURL, urlStr.hasPrefix("data:image") {
            if let flyer = SafeImage.fromDataURL(urlStr) {
                Image(uiImage: flyer)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        } else if let urlStr = event.flyerURL, let url = URL(string: urlStr), url.isSafeExternalLink {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 10))
                case .failure:
                    EmptyView()
                default:
                    ProgressView().frame(maxWidth: .infinity, minHeight: 60)
                }
            }
        }
    }

    private func infoRow(icon: String, label: String, value: String, tappable: Bool = false)
        -> some View
    {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(event.accentColor)
                .frame(width: 20)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(label.uppercased())
                    .font(.system(size: fontSize - 5, weight: .semibold))
                    .foregroundColor(.secondary)
                    .kerning(0.5)
                Text(value)
                    .font(.system(size: fontSize - 2))
                    .foregroundColor(tappable ? .accentColor : .primary)
                    .underline(tappable)
            }
        }
    }
}

#Preview {
    NavigationView {
        MetropolisEvents()
    }
}
