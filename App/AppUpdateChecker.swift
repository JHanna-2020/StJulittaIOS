import Foundation

enum AppUpdateChecker {
    static func checkForUpdate(bundleID: String) async -> (storeVersion: String, storeURL: URL?)? {
        guard let url = URL(string: "https://itunes.apple.com/lookup?bundleId=\(bundleID)") else { return nil }
        let request = URLRequest(url: url, timeoutInterval: 10)
        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = (json["results"] as? [[String: Any]])?.first,
              let version = results["version"] as? String else { return nil }
        let storeURL = (results["trackId"] as? Int)
            .flatMap { URL(string: "https://apps.apple.com/app/id\($0)") }
        return (version, storeURL)
    }

    static func isUpdateAvailable(current: String, latest: String) -> Bool {
        current.compare(latest, options: .numeric) == .orderedAscending
    }
}
