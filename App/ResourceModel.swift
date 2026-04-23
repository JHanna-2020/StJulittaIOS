//
//  ResourceModel.swift
//  App
//
//  Created by John Hanna on 3/26/26.
//
import SwiftUI
import FirebaseFirestore
import Combine
struct Resource: Codable, Identifiable {
    let id = UUID()
    let title: String
    let url: String

    enum CodingKeys: String, CodingKey {
        case title
        case url
    }
}

struct DynamicResource: Identifiable {
    let id: String
    let title: String
    let url: String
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
                    return DynamicResource(id: doc.documentID, title: title, url: url)
                }
            }
    }

    func add(title: String, url: String) {
        db.collection("resources").addDocument(data: [
            "title": title,
            "url": url,
            "createdAt": FieldValue.serverTimestamp()
        ])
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
