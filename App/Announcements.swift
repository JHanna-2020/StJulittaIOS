import SwiftUI
import Firebase
import FirebaseFirestore
import Combine

struct Announcements: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16
    @EnvironmentObject private var store: NotificationStore
    @State private var newIDs: Set<String> = []

    private var dateFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }

    var body: some View {
        Group {
            if store.notifications.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "bell.slash")
                        .font(.system(size: 48, weight: .thin))
                        .foregroundColor(.secondary)
                    Text("No announcements yet")
                        .font(.system(size: appFontSize))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(store.notifications) { notification in
                    HStack(alignment: .top, spacing: 10) {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 8, height: 8)
                            .padding(.top, 6)
                            .opacity(newIDs.contains(notification.id) ? 1 : 0)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(notification.message)
                                .font(.system(size: appFontSize, weight: .medium))
                            Text(dateFormatter.string(from: notification.timestamp))
                                .font(.system(size: appFontSize - 3))
                                .foregroundColor(.secondary)

                            if let urlString = notification.attachmentURL,
                               let type = notification.attachmentType {
                                if type == "image" {
                                    AttachmentImageView(urlString: urlString, fontSize: appFontSize)
                                        .frame(maxWidth: .infinity)
                                        .frame(maxHeight: 220)
                                        .padding(.top, 4)
                                } else if type == "pdf", let pdfURL = URL(string: urlString), pdfURL.isSafeExternalLink {
                                    Button {
                                        UIApplication.shared.open(pdfURL)
                                    } label: {
                                        Label("View PDF", systemImage: "doc.fill")
                                            .font(.system(size: appFontSize - 1))
                                            .foregroundColor(.accentColor)
                                    }
                                    .padding(.top, 4)
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Announcements")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            newIDs = store.unreadIDs()
            store.markAllRead()
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
                withAnimation { newIDs = [] }
            }
        }
    }
}


struct AppNotification: Identifiable {
    let id: String
    let message: String
    let timestamp: Date
    let attachmentURL: String?
    let attachmentType: String?  // "image" or "pdf"
}

class NotificationStore: ObservableObject {
    @Published var notifications: [AppNotification] = []
    @Published var unreadCount: Int = 0

    private var listener: ListenerRegistration?
    private let lastSeenKey = "lastSeenAnnouncementDate"

    private var lastSeenDate: Date {
        let val = UserDefaults.standard.double(forKey: lastSeenKey)
        return val == 0 ? .distantPast : Date(timeIntervalSince1970: val)
    }

    func unreadIDs() -> Set<String> {
        Set(notifications.filter { $0.timestamp > lastSeenDate }.map { $0.id })
    }

    func markAllRead() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastSeenKey)
        unreadCount = 0
    }

    func startListening() {
        // Called every time the home tab reappears; keep a single listener.
        guard listener == nil else { return }
        listener = Firestore.firestore()
            .collection("notifications")
            .order(by: "timestamp", descending: true)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self else { return }
                if let error = error {
                    #if DEBUG
                    print("Firestore error:", error.localizedDescription)
                    #endif
                    return
                }
                guard let snapshot else { return }

                let fetched = snapshot.documents.compactMap { doc -> AppNotification? in
                    guard let message = doc["message"] as? String,
                          let ts = doc["timestamp"] as? Timestamp else { return nil }
                    return AppNotification(
                        id: doc.documentID,
                        message: message,
                        timestamp: ts.dateValue(),
                        attachmentURL: doc["attachmentURL"] as? String,
                        attachmentType: doc["attachmentType"] as? String
                    )
                }

                DispatchQueue.main.async {
                    self.notifications = fetched
                    self.unreadCount = fetched.filter { $0.timestamp > self.lastSeenDate }.count
                }
            }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }
}

struct AttachmentImageView: View {
    let urlString: String
    let fontSize: Double

    @State private var showFullScreen = false
    @State private var resolvedImage: UIImage?

    private static let imageCache = NSCache<NSString, UIImage>()

    var body: some View {
        Group {
            if let uiImage = resolvedImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .cornerRadius(10)
                    .onTapGesture { showFullScreen = true }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .onAppear { resolveImage() }
        .fullScreenCover(isPresented: $showFullScreen) {
            if let uiImage = resolvedImage {
                FullScreenImageViewer(image: uiImage, isPresented: $showFullScreen)
            }
        }
    }

    private func resolveImage() {
        guard resolvedImage == nil else { return }
        if urlString.hasPrefix("data:image") {
            resolvedImage = SafeImage.fromDataURL(urlString)
        } else if let url = URL(string: urlString), url.isSafeExternalLink {
            if let cached = Self.imageCache.object(forKey: urlString as NSString) {
                resolvedImage = cached
                return
            }
            URLSession.shared.dataTask(with: url) { data, _, _ in
                if let data, let img = SafeImage.downsampled(data) {
                    Self.imageCache.setObject(img, forKey: urlString as NSString)
                    DispatchQueue.main.async { resolvedImage = img }
                }
            }.resume()
        }
    }
}

struct FullScreenImageViewer: View {
    let image: UIImage
    @Binding var isPresented: Bool
    @State private var scale: CGFloat = 1.0
    @State private var offset: CGSize = .zero

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnificationGesture()
                        .onChanged { scale = max(1, $0) }
                        .onEnded { _ in
                            if scale < 1.2 { withAnimation { scale = 1; offset = .zero } }
                        }
                )
                .gesture(
                    DragGesture()
                        .onChanged { if scale <= 1 { offset = $0.translation } }
                        .onEnded { val in
                            if scale <= 1 && abs(val.translation.height) > 80 {
                                isPresented = false
                            } else {
                                withAnimation { offset = .zero }
                            }
                        }
                )

            Button {
                isPresented = false
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.white)
                    .shadow(radius: 4)
            }
            .padding(20)
        }
    }
}

