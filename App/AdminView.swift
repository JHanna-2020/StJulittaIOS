import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import FirebaseMessaging
import PhotosUI
import UIKit

// MARK: - Admin Login View

struct AdminLoginView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @State private var email = ""
    @State private var password = ""
    @State private var isLoggedIn = false
    @State private var errorMessage = ""
    @State private var isLoading = false

    var body: some View {
        Group {
            if isLoggedIn {
                AdminNotificationView(onLogout: {
                    try? Auth.auth().signOut()
                    isLoggedIn = false
                })
            } else {
                loginForm
            }
        }
        .navigationTitle("Priest/Admin Access")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // Anonymous users (every regular app user) and accounts without the admin claim stay logged out.
            isLoggedIn = await AuthSession.isAdmin(Auth.auth().currentUser)
        }
    }

    private var loginForm: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 10) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 52))
                        .foregroundColor(.accentColor)
                    Text("Admin Sign In")
                        .font(.system(size: fontSize + 4, weight: .bold))
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 16)

                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Email")
                            .font(.system(size: fontSize - 2, weight: .medium))
                            .foregroundColor(.secondary)
                        TextField("admin@stjulittapearland.org", text: $email)
                            .font(.system(size: fontSize))
                            .keyboardType(.emailAddress)
                            .autocapitalization(.none)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground))
                            .cornerRadius(10)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Password")
                            .font(.system(size: fontSize - 2, weight: .medium))
                            .foregroundColor(.secondary)
                        SecureField("Password", text: $password)
                            .font(.system(size: fontSize))
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground))
                            .cornerRadius(10)
                    }

                    if !errorMessage.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.red)
                                .font(.system(size: 14))
                            Text(errorMessage)
                                .font(.system(size: fontSize - 2))
                                .foregroundColor(.red)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 2)
                    }
                }

                Button(action: login) {
                    Group {
                        if isLoading {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(.white)
                        } else {
                            Text("Sign In")
                                .font(.system(size: fontSize, weight: .semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(email.isEmpty || password.isEmpty || isLoading)
                .opacity((email.isEmpty || password.isEmpty) ? 0.5 : 1)
            }
            .padding(24)
        }
        .background(Color(.systemGroupedBackground))
    }

    private func login() {
        errorMessage = ""
        isLoading = true
        Task {
            do {
                let result = try await Auth.auth().signIn(withEmail: email, password: password)
                if await AuthSession.isAdmin(result.user) {
                    isLoggedIn = true
                } else {
                    try? Auth.auth().signOut()
                    errorMessage = "This account doesn't have admin access."
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            password = ""
            isLoading = false
        }
    }
}

// MARK: - Admin Notification View

struct AdminNotificationView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    let onLogout: () -> Void

    @State private var message = ""
    @State private var sendState: SendState = .idle
    @State private var showLogoutConfirm = false
    @State private var recentAnnouncements: [SentAnnouncement] = []

    @State private var selectedImage: UIImage?
    @State private var selectedImageItem: PhotosPickerItem?
    @State private var isUploadingAttachment = false

    private let maxChars = 300

    enum SendState {
        case idle, sending, success, failure(String)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let user = Auth.auth().currentUser {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundColor(.green)
                        Text("Signed in as \(user.email ?? "admin")")
                            .font(.system(size: fontSize - 2))
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(10)
                }

                VStack(alignment: .leading, spacing: 14) {
                    Label("New Announcement", systemImage: "bell.badge.fill")
                        .font(.system(size: fontSize + 1, weight: .semibold))

                    ZStack(alignment: .topLeading) {
                        if message.isEmpty {
                            Text("Type your announcement here…")
                                .font(.system(size: fontSize))
                                .foregroundColor(Color(.placeholderText))
                                .padding(EdgeInsets(top: 10, leading: 6, bottom: 0, trailing: 6))
                        }
                        TextEditor(text: $message)
                            .font(.system(size: fontSize))
                            .frame(minHeight: 120)
                            .onChange(of: message) { _, val in
                                if val.count > maxChars { message = String(val.prefix(maxChars)) }
                            }
                    }
                    .padding(6)
                    .background(Color(.systemGroupedBackground))
                    .cornerRadius(10)

                    HStack {
                        Text("\(message.count)/\(maxChars)")
                            .font(.system(size: fontSize - 3))
                            .foregroundColor(message.count > maxChars - 20 ? .orange : .secondary)
                        Spacer()
                    }

                    HStack(spacing: 10) {
                        PhotosPicker(
                            selection: $selectedImageItem,
                            matching: .images,
                            photoLibrary: .shared()
                        ) {
                            Label("Add Image", systemImage: "photo")
                                .font(.system(size: fontSize - 1))
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(Color(.systemGroupedBackground))
                                .cornerRadius(8)
                        }
                        .onChange(of: selectedImageItem) { _, item in
                            Task {
                                if let data = try? await item?.loadTransferable(type: Data.self),
                                   let image = UIImage(data: data) {
                                    selectedImage = image
                                }
                            }
                        }
                    }

                    if let image = selectedImage {
                        HStack(spacing: 10) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 60, height: 60)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            Text("Image selected")
                                .font(.system(size: fontSize - 2))
                                .foregroundColor(.secondary)
                            Spacer()
                            Button { selectedImage = nil; selectedImageItem = nil } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(10)
                        .background(Color(.systemGroupedBackground))
                        .cornerRadius(8)
                    }

                    switch sendState {
                    case .success:
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                            Text("Announcement sent to all members.")
                                .font(.system(size: fontSize - 1))
                                .foregroundColor(.green)
                        }
                    case .failure(let msg):
                        HStack(spacing: 8) {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.red)
                            Text(msg)
                                .font(.system(size: fontSize - 1))
                                .foregroundColor(.red)
                        }
                    default:
                        EmptyView()
                    }

                    Button(action: send) {
                        Group {
                            if case .sending = sendState {
                                ProgressView().progressViewStyle(.circular).tint(.white)
                            } else {
                                Label("Send to All Members", systemImage: "paperplane.fill")
                                    .font(.system(size: fontSize, weight: .semibold))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(message.trimmingCharacters(in: .whitespaces).isEmpty ? Color.gray : Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }
                    .disabled(message.trimmingCharacters(in: .whitespaces).isEmpty || isUploadingAttachment || {
                        if case .sending = sendState { return true }
                        return false
                    }())
                }
                .padding(18)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(14)
                .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)

                if !recentAnnouncements.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Recent Announcements")
                            .font(.system(size: fontSize, weight: .semibold))
                            .padding(.horizontal, 4)

                        ForEach(recentAnnouncements) { item in
                            SwipeableAnnouncementRow(
                                item: item,
                                fontSize: fontSize,
                                onResend: {
                                    message = item.message
                                    sendState = .idle
                                },
                                onDelete: { deleteAnnouncement(item) }
                            )
                        }
                    }
                }

                NavigationLink { AdminCampView() } label: {
                    Label("Manage Diocese Camps", systemImage: "tent.fill")
                        .font(.system(size: fontSize))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Color(.secondarySystemGroupedBackground))
                        .foregroundColor(.primary)
                        .cornerRadius(12)
                }

                NavigationLink { AdminConfessionsView() } label: {
                    Label("Manage Confessions", systemImage: "clock.badge.checkmark")
                        .font(.system(size: fontSize))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Color(.secondarySystemGroupedBackground))
                        .foregroundColor(.primary)
                        .cornerRadius(12)
                }

                NavigationLink { AdminPlaylistView() } label: {
                    Label("Manage Playlists", systemImage: "music.note.list")
                        .font(.system(size: fontSize))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Color(.secondarySystemGroupedBackground))
                        .foregroundColor(.primary)
                        .cornerRadius(12)
                }

                NavigationLink { AdminResourceView() } label: {
                    Label("Manage Resources", systemImage: "link.badge.plus")
                        .font(.system(size: fontSize))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Color(.secondarySystemGroupedBackground))
                        .foregroundColor(.primary)
                        .cornerRadius(12)
                }

                Button(role: .destructive) {
                    showLogoutConfirm = true
                } label: {
                    Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: fontSize))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Color(.secondarySystemGroupedBackground))
                        .foregroundColor(.red)
                        .cornerRadius(12)
                }
                .confirmationDialog("Sign out of admin access?", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
                    Button("Sign Out", role: .destructive, action: onLogout)
                    Button("Cancel", role: .cancel) {}
                }
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Send Announcement")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: loadRecent)
    }

    private func send() {
        let trimmed = message.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        sendState = .sending

        Task {
            do {
                guard let user = Auth.auth().currentUser else {
                    DispatchQueue.main.async { sendState = .failure("Not logged in") }
                    return
                }

                var attachmentURL: String?
                var attachmentType: String?
                if selectedImage != nil {
                    DispatchQueue.main.async { isUploadingAttachment = true }
                    if let result = try await uploadAttachment() {
                        attachmentURL = result.url
                        attachmentType = result.type
                    }
                    DispatchQueue.main.async { isUploadingAttachment = false }
                }

                let token = try await user.getIDToken()
                WorkerClient.post([
                    "service": "notify",
                    "message": trimmed,
                    "token": token
                ]) { data, response, error in
                    DispatchQueue.main.async {
                        if let error {
                            sendState = .failure(error.localizedDescription)
                            return
                        }

                        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                        if status == 200 {
                            sendState = .success
                            message = ""
                            selectedImage = nil
                            selectedImageItem = nil

                            var docData: [String: Any] = [
                                "message": trimmed,
                                "timestamp": FieldValue.serverTimestamp()
                            ]
                            if let url = attachmentURL, let type = attachmentType {
                                docData["attachmentURL"] = url
                                docData["attachmentType"] = type
                            }
                            Firestore.firestore().collection("notifications").addDocument(data: docData) { error in
                                if let error {
                                    sendState = .failure("The notification was sent, but it couldn't be saved to the Announcements page: \(error.localizedDescription)")
                                }
                                loadRecent()
                            }
                        } else if let data, let responseString = String(data: data, encoding: .utf8) {
                            sendState = .failure("\(responseString) (\(status))")
                        } else {
                            sendState = .failure("Failed to send (status \(status))")
                        }
                    }
                }

            } catch {
                DispatchQueue.main.async {
                    isUploadingAttachment = false
                    sendState = .failure(error.localizedDescription)
                }
            }
        }
    }

    private func uploadAttachment() async throws -> (url: String, type: String)? {
        guard let image = selectedImage else { return nil }
        let maxDim: CGFloat = 800
        let scale = min(maxDim / image.size.width, maxDim / image.size.height, 1.0)
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }
        guard let data = resized.jpegData(compressionQuality: 0.4) else { return nil }
        return ("data:image/jpeg;base64," + data.base64EncodedString(), "image")
    }

    private func deleteAnnouncement(_ item: SentAnnouncement) {
        Firestore.firestore().collection("notifications").document(item.id).delete { error in
            if error == nil {
                recentAnnouncements.removeAll { $0.id == item.id }
            }
        }
    }

    private func loadRecent() {
        Firestore.firestore()
            .collection("notifications")
            .order(by: "timestamp", descending: true)
            .limit(to: 5)
            .getDocuments { snapshot, _ in
                guard let snapshot else { return }
                recentAnnouncements = snapshot.documents.compactMap { doc in
                    guard let msg = doc["message"] as? String,
                          let ts = doc["timestamp"] as? Timestamp else { return nil }
                    return SentAnnouncement(id: doc.documentID, message: msg, timestamp: ts.dateValue())
                }
            }
    }
}

// MARK: - Swipeable Announcement Row

struct SwipeableAnnouncementRow: View {
    let item: SentAnnouncement
    let fontSize: Double
    let onResend: () -> Void
    let onDelete: () -> Void

    @State private var offset: CGFloat = 0
    private let threshold: CGFloat = 80

    var body: some View {
        ZStack {
            if offset > 0 {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.accentColor)
                    .overlay(
                        Label("Resend", systemImage: "arrow.clockwise")
                            .foregroundColor(.white)
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.leading, 16),
                        alignment: .leading
                    )
            }
            if offset < 0 {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.red)
                    .overlay(
                        Label("Delete", systemImage: "trash")
                            .foregroundColor(.white)
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.trailing, 16),
                        alignment: .trailing
                    )
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.message)
                    .font(.system(size: fontSize - 1))
                    .foregroundColor(.primary)
                Text(item.timestamp.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: fontSize - 3))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(10)
            .offset(x: offset)
            .gesture(
                DragGesture()
                    .onChanged { value in offset = value.translation.width }
                    .onEnded { value in
                        let translation = value.translation.width
                        if translation > threshold {
                            withAnimation(.easeOut(duration: 0.2)) { offset = 0 }
                            onResend()
                        } else if translation < -threshold {
                            withAnimation(.easeOut(duration: 0.25)) { offset = -400 }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { onDelete() }
                        } else {
                            withAnimation(.spring()) { offset = 0 }
                        }
                    }
            )
        }
        .clipped()
    }
}

// MARK: - Sent Announcement Model

struct SentAnnouncement: Identifiable {
    let id: String
    let message: String
    let timestamp: Date
}

// MARK: - Admin Playlist View

struct AdminPlaylistView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @StateObject private var store = PlaylistStore()

    @State private var title = ""
    @State private var urlString = ""
    @State private var imageURLString = ""
    @State private var errorMessage = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    Label("Add Playlist", systemImage: "plus.circle.fill")
                        .font(.system(size: fontSize + 1, weight: .semibold))

                    VStack(spacing: 10) {
                        TextField("Playlist Title", text: $title)
                            .font(.system(size: fontSize))
                            .padding(12)
                            .background(Color(.systemGroupedBackground))
                            .cornerRadius(10)

                        TextField("YouTube Playlist URL", text: $urlString)
                            .font(.system(size: fontSize))
                            .keyboardType(.URL)
                            .autocapitalization(.none)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(Color(.systemGroupedBackground))
                            .cornerRadius(10)

                        TextField("Thumbnail Image URL (optional)", text: $imageURLString)
                            .font(.system(size: fontSize))
                            .keyboardType(.URL)
                            .autocapitalization(.none)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(Color(.systemGroupedBackground))
                            .cornerRadius(10)
                    }

                    if !errorMessage.isEmpty {
                        Text(errorMessage)
                            .font(.system(size: fontSize - 2))
                            .foregroundColor(.red)
                    }

                    Button(action: addPlaylist) {
                        Text("Add Playlist")
                            .font(.system(size: fontSize, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(title.isEmpty || urlString.isEmpty ? Color.gray : Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    .disabled(title.isEmpty || urlString.isEmpty)
                }
                .padding(18)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(14)
                .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)

                if !store.dynamicPlaylists.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Added Playlists")
                            .font(.system(size: fontSize, weight: .semibold))
                            .padding(.horizontal, 4)

                        ForEach(store.dynamicPlaylists) { playlist in
                            HStack(spacing: 12) {
                                if let imageURL = playlist.imageURL, let url = URL(string: imageURL) {
                                    AsyncImage(url: url) { image in
                                        image.resizable().scaledToFill()
                                    } placeholder: {
                                        ProgressView()
                                    }
                                    .frame(width: 48, height: 48)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(playlist.title)
                                        .font(.system(size: fontSize - 1, weight: .medium))
                                    Text(playlist.playlistId)
                                        .font(.system(size: fontSize - 3))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    store.delete(playlist)
                                } label: {
                                    Image(systemName: "trash").foregroundColor(.red)
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground))
                            .cornerRadius(10)
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Manage Playlists")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.load() }
    }

    private func addPlaylist() {
        errorMessage = ""
        guard let playlistId = extractPlaylistId(from: urlString) else {
            errorMessage = "Could not find a playlist ID in that URL."
            return
        }
        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        let imageURL = imageURLString.trimmingCharacters(in: .whitespaces)
        store.add(title: trimmedTitle, playlistId: playlistId, imageURL: imageURL.isEmpty ? nil : imageURL)
        title = ""
        urlString = ""
        imageURLString = ""
    }

    private func extractPlaylistId(from urlString: String) -> String? {
        guard let url = URL(string: urlString),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let listItem = components.queryItems?.first(where: { $0.name == "list" }) else { return nil }
        return listItem.value
    }
}

// MARK: - Admin Resource View

struct AdminResourceView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @StateObject private var store = ResourceStore()

    @State private var title = ""
    @State private var urlString = ""
    @State private var androidUrlString = ""
    @State private var errorMessage = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    Label("Add Resource", systemImage: "plus.circle.fill")
                        .font(.system(size: fontSize + 1, weight: .semibold))

                    VStack(spacing: 10) {
                        TextField("Title", text: $title)
                            .font(.system(size: fontSize))
                            .padding(12)
                            .background(Color(.systemGroupedBackground))
                            .cornerRadius(10)

                        TextField("iOS URL (App Store)", text: $urlString)
                            .font(.system(size: fontSize))
                            .keyboardType(.URL)
                            .autocapitalization(.none)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(Color(.systemGroupedBackground))
                            .cornerRadius(10)

                        TextField("Android URL (Play Store, optional)", text: $androidUrlString)
                            .font(.system(size: fontSize))
                            .keyboardType(.URL)
                            .autocapitalization(.none)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(Color(.systemGroupedBackground))
                            .cornerRadius(10)
                    }

                    if !errorMessage.isEmpty {
                        Text(errorMessage)
                            .font(.system(size: fontSize - 2))
                            .foregroundColor(.red)
                    }

                    Button(action: addResource) {
                        Text("Add Resource")
                            .font(.system(size: fontSize, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(title.isEmpty || urlString.isEmpty ? Color.gray : Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    .disabled(title.isEmpty || urlString.isEmpty)
                }
                .padding(18)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(14)
                .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)

                if !store.dynamicResources.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Added Resources")
                            .font(.system(size: fontSize, weight: .semibold))
                            .padding(.horizontal, 4)

                        ForEach(store.dynamicResources) { resource in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(resource.title)
                                        .font(.system(size: fontSize - 1, weight: .medium))
                                    Text("iOS: \(resource.url)")
                                        .font(.system(size: fontSize - 3))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                    if let android = resource.androidUrl {
                                        Text("Android: \(android)")
                                            .font(.system(size: fontSize - 3))
                                            .foregroundColor(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    store.delete(resource)
                                } label: {
                                    Image(systemName: "trash").foregroundColor(.red)
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground))
                            .cornerRadius(10)
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Manage Resources")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.load() }
    }

    private func addResource() {
        errorMessage = ""
        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        let trimmedURL = urlString.trimmingCharacters(in: .whitespaces)
        let trimmedAndroid = androidUrlString.trimmingCharacters(in: .whitespaces)
        if !trimmedURL.lowercased().hasPrefix("https://") {
            errorMessage = "An iOS URL starting with https:// is required."
            return
        }
        if !trimmedAndroid.isEmpty && !trimmedAndroid.lowercased().hasPrefix("https://") {
            errorMessage = "Android URL must start with https://"
            return
        }
        store.add(title: trimmedTitle, url: trimmedURL, androidUrl: trimmedAndroid) { error in
            if let error { errorMessage = "Couldn't add the resource: \(error.localizedDescription)" }
        }
        title = ""
        urlString = ""
        androidUrlString = ""
    }
}

// MARK: - Admin Camp View

private let campColorOptions: [(name: String, color: Color)] = [
    ("teal", .teal), ("blue", .blue), ("green", .green), ("pink", .pink),
    ("orange", .orange), ("purple", .purple), ("red", .red), ("indigo", .indigo)
]

struct AdminCampView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @StateObject private var campStore = CampStore()

    // Form fields
    @State private var title = ""
    @State private var theme = ""
    @State private var verse = ""
    @State private var verseRef = ""
    @State private var dates = ""
    @State private var venueName = ""
    @State private var venueAddress = ""
    @State private var who = ""
    @State private var cost = ""
    @State private var registrationWindow = ""
    @State private var registrationURL = ""
    @State private var contactPhone = ""
    @State private var selectedColorName = "blue"

    @State private var selectedFlyerItem: PhotosPickerItem?
    @State private var flyerImage: UIImage?
    @State private var isSaving = false
    @State private var errorMessage = ""
    @State private var showDeleteConfirm: String? = nil

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                addCampSection
                existingCampsSection
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Manage Camps")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { campStore.load() }
    }

    // MARK: Add form

    private var addCampSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Add New Camp", systemImage: "plus.circle.fill")
                .font(.system(size: fontSize + 1, weight: .semibold))

            Group {
                field("Title *", text: $title)
                field("Theme / Subtitle", text: $theme)
                field("Bible Verse", text: $verse)
                field("Verse Reference (e.g. Ephesians 2:10)", text: $verseRef)
                field("Dates *  (e.g. July 3–5, 2026)", text: $dates)
                field("Venue Name *", text: $venueName)
                field("Venue Address *", text: $venueAddress)
                field("Who It's For *  (e.g. HS Girls)", text: $who)
                field("Cost  (e.g. $220)", text: $cost)
                field("Registration Window", text: $registrationWindow)
                field("Registration URL", text: $registrationURL, keyboard: .URL)
                field("Contact Phone", text: $contactPhone, keyboard: .phonePad)
            }

            colorPicker
            flyerPicker

            if !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.system(size: fontSize - 2))
                    .foregroundColor(.red)
            }

            Button(action: saveCamp) {
                Group {
                    if isSaving {
                        ProgressView().progressViewStyle(.circular).tint(.white)
                    } else {
                        Text("Add Camp")
                            .font(.system(size: fontSize, weight: .semibold))
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(canSave ? Color.accentColor : Color.gray)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .disabled(!canSave || isSaving)
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty &&
        !dates.trimmingCharacters(in: .whitespaces).isEmpty &&
        !venueName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !venueAddress.trimmingCharacters(in: .whitespaces).isEmpty &&
        !who.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func field(_ placeholder: String, text: Binding<String>, keyboard: UIKeyboardType = .default) -> some View {
        TextField(placeholder, text: text)
            .font(.system(size: fontSize - 1))
            .keyboardType(keyboard)
            .autocapitalization(keyboard == .URL ? .none : .sentences)
            .autocorrectionDisabled(keyboard == .URL)
            .padding(10)
            .background(Color(.systemGroupedBackground))
            .cornerRadius(8)
    }

    private var colorPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Accent Color")
                .font(.system(size: fontSize - 3, weight: .semibold))
                .foregroundColor(.secondary)
            HStack(spacing: 10) {
                ForEach(campColorOptions, id: \.name) { option in
                    Button {
                        selectedColorName = option.name
                    } label: {
                        ZStack {
                            Circle().fill(option.color).frame(width: 30, height: 30)
                            if selectedColorName == option.name {
                                Circle().stroke(Color.primary, lineWidth: 2).frame(width: 34, height: 34)
                                Image(systemName: "checkmark")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var flyerPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Flyer Image")
                .font(.system(size: fontSize - 3, weight: .semibold))
                .foregroundColor(.secondary)

            PhotosPicker(selection: $selectedFlyerItem, matching: .images, photoLibrary: .shared()) {
                Label(flyerImage == nil ? "Choose Flyer" : "Change Flyer", systemImage: "photo")
                    .font(.system(size: fontSize - 1))
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(Color(.systemGroupedBackground))
                    .cornerRadius(8)
            }
            .onChange(of: selectedFlyerItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        flyerImage = img
                    }
                }
            }

            if let img = flyerImage {
                HStack(spacing: 10) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 60, height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Text("Flyer selected")
                        .font(.system(size: fontSize - 2))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button { flyerImage = nil; selectedFlyerItem = nil } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(Color(.systemGroupedBackground))
                .cornerRadius(8)
            }
        }
    }

    // MARK: Existing camps list

    @ViewBuilder
    private var existingCampsSection: some View {
        if !campStore.camps.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Added Camps")
                    .font(.system(size: fontSize, weight: .semibold))
                    .padding(.horizontal, 4)

                ForEach(campStore.camps) { camp in
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(camp.accentColor.opacity(0.15))
                                .frame(width: 40, height: 40)
                            Image(systemName: camp.icon)
                                .foregroundColor(camp.accentColor)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(camp.title)
                                .font(.system(size: fontSize - 1, weight: .medium))
                            Text(camp.dates)
                                .font(.system(size: fontSize - 3))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(role: .destructive) {
                            if let fid = camp.firestoreId { showDeleteConfirm = fid }
                        } label: {
                            Image(systemName: "trash").foregroundColor(.red)
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(10)
                    .confirmationDialog("Delete \"\(camp.title)\"?", isPresented: Binding(
                        get: { showDeleteConfirm == camp.firestoreId },
                        set: { if !$0 { showDeleteConfirm = nil } }
                    ), titleVisibility: .visible) {
                        Button("Delete", role: .destructive) {
                            if let fid = camp.firestoreId { campStore.delete(firestoreId: fid) }
                            showDeleteConfirm = nil
                        }
                        Button("Cancel", role: .cancel) { showDeleteConfirm = nil }
                    }
                }
            }
        }
    }

    // MARK: Save

    private func saveCamp() {
        errorMessage = ""
        isSaving = true

        var flyerData: String? = nil
        if let img = flyerImage {
            let maxDim: CGFloat = 900
            let scale = min(maxDim / img.size.width, maxDim / img.size.height, 1.0)
            let newSize = CGSize(width: img.size.width * scale, height: img.size.height * scale)
            let renderer = UIGraphicsImageRenderer(size: newSize)
            let resized = renderer.image { _ in img.draw(in: CGRect(origin: .zero, size: newSize)) }
            if let jpegData = resized.jpegData(compressionQuality: 0.5) {
                flyerData = "data:image/jpeg;base64," + jpegData.base64EncodedString()
            }
        }

        var doc: [String: Any] = [
            "title": title.trimmingCharacters(in: .whitespaces),
            "dates": dates.trimmingCharacters(in: .whitespaces),
            "venueName": venueName.trimmingCharacters(in: .whitespaces),
            "venueAddress": venueAddress.trimmingCharacters(in: .whitespaces),
            "who": who.trimmingCharacters(in: .whitespaces),
            "accentColor": selectedColorName,
            "createdAt": FieldValue.serverTimestamp()
        ]
        let optionals: [(String, String)] = [
            ("theme", theme), ("verse", verse), ("verseRef", verseRef),
            ("cost", cost), ("registrationWindow", registrationWindow),
            ("registrationURL", registrationURL), ("contactPhone", contactPhone)
        ]
        for (key, val) in optionals {
            let trimmed = val.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty { doc[key] = trimmed }
        }
        if let flyerData { doc["flyerImageData"] = flyerData }

        Firestore.firestore().collection("diocesanCamps").addDocument(data: doc) { error in
            isSaving = false
            if let error {
                errorMessage = error.localizedDescription
            } else {
                resetForm()
            }
        }
    }

    private func resetForm() {
        title = ""; theme = ""; verse = ""; verseRef = ""; dates = ""
        venueName = ""; venueAddress = ""; who = ""; cost = ""
        registrationWindow = ""; registrationURL = ""; contactPhone = ""
        selectedColorName = "blue"; flyerImage = nil; selectedFlyerItem = nil
    }
}
