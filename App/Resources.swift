import SwiftUI
import Combine
import FirebaseFirestore

// MARK: - Models

struct Resource: Codable, Identifiable {
    let id = UUID()
    let title: String
    let url: String

    enum CodingKeys: String, CodingKey {
        case title, url
    }
}

struct DynamicResource: Identifiable {
    let id: String
    let title: String
    let url: String
    let androidUrl: String?
}

// MARK: - Resource Store

class ResourceStore: ObservableObject {
    @Published var dynamicResources: [DynamicResource] = []
    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?

    deinit { listener?.remove() }

    func load() {
        guard listener == nil else { return }
        listener = db.collection("resources")
            .order(by: "createdAt")
            .addSnapshotListener { [weak self] snapshot, _ in
                guard let snapshot else { return }
                //  FIXED: Added explicit return type path '-> DynamicResource?'
                let resources = snapshot.documents.compactMap { doc -> DynamicResource? in
                    guard let title = doc["title"] as? String,
                          let url = doc["url"] as? String else { return nil }
                    return DynamicResource(
                        id: doc.documentID,
                        title: title,
                        url: url,
                        androidUrl: doc["androidUrl"] as? String
                    )
                }
                DispatchQueue.main.async {
                    self?.dynamicResources = resources
                }
            }
    }

    func add(title: String, url: String, androidUrl: String = "", completion: @escaping (Error?) -> Void) {
        var data: [String: Any] = [
            "title": title,
            "url": url,
            "createdAt": FieldValue.serverTimestamp()
        ]
        if !androidUrl.isEmpty { data["androidUrl"] = androidUrl }
        db.collection("resources").addDocument(data: data, completion: completion)
    }

    func delete(_ resource: DynamicResource) {
        db.collection("resources").document(resource.id).delete()
    }
}

// MARK: - Helper Functions

func loadResources() -> [Resource] {
    guard let url = Bundle.main.url(forResource: "resources", withExtension: "json"),
          let data = try? Data(contentsOf: url),
          let decoded = try? JSONDecoder().decode([Resource].self, from: data)
    else {
        #if DEBUG
        print("Failed to load resources.json")
        #endif
        return []
    }
    return decoded
}

// MARK: - Views

struct ResourcesView: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16
    @State private var staticResources: [Resource] = []
    @StateObject private var store = ResourceStore()

    var body: some View {
        List {
            ForEach(staticResources) { resource in
                ResourceRow(title: resource.title, url: resource.url, fontSize: appFontSize)
            }
            ForEach(store.dynamicResources) { resource in
                ResourceRow(title: resource.title, url: resource.url, fontSize: appFontSize)
            }
        }
        .onAppear {
            staticResources = loadResources()
            store.load()
        }
        .navigationTitle("Resources")
    }
}

private struct ResourceRow: View {
    let title: String
    let url: String
    let fontSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: fontSize, weight: .semibold))
            Button(url) {
                if let link = URL(string: url), link.isSafeExternalLink {
                    UIApplication.shared.open(link)
                }
            }
            .font(.system(size: fontSize - 3))
            .foregroundColor(.accentColor)
            .lineLimit(1)
        }
        .padding(.vertical, 4)
    }
}
