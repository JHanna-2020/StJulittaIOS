//
//  ResourceModel.swift
//  App
//
//  Created by John Hanna on 3/26/26.
//
import SwiftUI
struct Resource: Codable, Identifiable {
    let id = UUID()
    let title: String
    let url: String

    enum CodingKeys: String, CodingKey {
        case title
        case url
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
