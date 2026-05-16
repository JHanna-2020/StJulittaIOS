import SwiftUI
import Combine
import FirebaseFirestore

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

class ResourceStore: ObservableObject {
    @Published var dynamicResources: [DynamicResource] = []
    private let db = Firestore.firestore()

    func load() {
        db.collection("resources")
            .order(by: "createdAt")
            .addSnapshotListener { snapshot, _ in
                guard let snapshot else { return }
                self.dynamicResources = snapshot.documents.compactMap { doc in
                    guard let title = doc["title"] as? String,
                          let url = doc["url"] as? String else { return nil }
                    return DynamicResource(id: doc.documentID, title: title, url: url, androidUrl: doc["androidUrl"] as? String)
                }
            }
    }

    func add(title: String, url: String, androidUrl: String = "") {
        var data: [String: Any] = [
            "title": title,
            "url": url,
            "createdAt": FieldValue.serverTimestamp()
        ]
        if !androidUrl.isEmpty { data["androidUrl"] = androidUrl }
        db.collection("resources").addDocument(data: data)
    }

    func delete(_ resource: DynamicResource) {
        db.collection("resources").document(resource.id).delete()
    }
}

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
