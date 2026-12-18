import Foundation
import ImageIO
import Security
import UIKit
import FirebaseAuth
#if canImport(FirebaseAppCheck)
import FirebaseAppCheck
import FirebaseCore
#endif

// MARK: - Auth Session

enum AuthSession {
    /// Returns the current Firebase user, signing in anonymously if nobody is signed in.
    /// Anonymous sign-in gives each device a stable uid that Firestore rules use to tie
    /// a confession booking to the person who made it.
    static func currentUser() async throws -> User {
        if let user = Auth.auth().currentUser { return user }
        return try await Auth.auth().signInAnonymously().user
    }

    /// True only for real (non-anonymous) accounts carrying the `admin` custom claim.
    static func isAdmin(_ user: User?) async -> Bool {
        guard let user, !user.isAnonymous,
              let result = try? await user.getIDTokenResult(forcingRefresh: true) else { return false }
        return result.claims["admin"] as? Bool == true
    }
}

// MARK: - App Check

#if canImport(FirebaseAppCheck)
final class StJulittaAppCheckFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        #if DEBUG
        return AppCheckDebugProvider(app: app)
        #else
        return AppAttestProvider(app: app)
        #endif
    }
}
#endif

// MARK: - Worker Client

enum WorkerClient {
    static let url = URL(string: "https://api.media-d35.workers.dev/")!

    /// Builds a POST to the Cloudflare Worker, attaching an App Check token when available.
    static func request(payload: [String: Any]) async -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        #if canImport(FirebaseAppCheck)
        if let token = try? await AppCheck.appCheck().token(forcingRefresh: false) {
            request.setValue(token.token, forHTTPHeaderField: "X-Firebase-AppCheck")
        }
        #endif
        return request
    }

    /// Async/await POST.
    static func post(_ payload: [String: Any]) async throws -> (Data, URLResponse) {
        try await URLSession.shared.data(for: request(payload: payload))
    }

    /// Callback-style POST for callers that still use completion handlers.
    static func post(_ payload: [String: Any],
                     completion: @escaping @Sendable (Data?, URLResponse?, Error?) -> Void) {
        Task {
            let request = await request(payload: payload)
            URLSession.shared.dataTask(with: request, completionHandler: completion).resume()
        }
    }
}

// MARK: - Safe Links

extension URL {
    /// Only https links from server-provided content may be opened, so a tampered
    /// Firestore document can't launch tel:, sms:, or other apps' URL schemes.
    var isSafeExternalLink: Bool {
        scheme?.lowercased() == "https" && host?.isEmpty == false
    }
}

// MARK: - Safe Image Decoding

enum SafeImage {
    /// Largest base64 payload accepted from Firestore (a document can't exceed ~1 MiB anyway).
    static let maxEncodedLength = 900_000
    /// Images are downsampled to at most this many pixels on the long edge.
    static let maxPixelSize = 1600

    /// Decodes a `data:image/...;base64,` URL with a size cap and downsampling,
    /// so a crafted image can't exhaust memory when decoded.
    static func fromDataURL(_ string: String) -> UIImage? {
        guard string.hasPrefix("data:image/"),
              string.count <= maxEncodedLength,
              let comma = string.firstIndex(of: ","),
              let data = Data(base64Encoded: String(string[string.index(after: comma)...])) else { return nil }
        return downsampled(data)
    }

    static func downsampled(_ data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

// MARK: - Keychain

enum KeychainStore {
    private static let service = "com.StJulittaPearland.app"

    static func set(_ value: String, for key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        var attributes = query
        attributes[kSecValueData as String] = Data(value.utf8)
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func string(for key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func remove(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}
