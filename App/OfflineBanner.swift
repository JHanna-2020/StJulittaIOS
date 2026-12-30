import SwiftUI

struct OfflineBanner: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.slash")
            Text("No connection — showing cached content")
                .font(.footnote)
        }
        .foregroundColor(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.orange)
    }
}

/// Shown in place of an empty list when loading failed and nothing is saved on the phone.
struct LoadFailedView: View {
    let message: String
    let fontSize: Double
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.icloud")
                .font(.system(size: 48, weight: .thin))
                .foregroundColor(.secondary)
                .accessibilityHidden(true)
            Text(message)
                .font(.system(size: fontSize))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Button("Try Again", action: retry)
                .font(.system(size: fontSize, weight: .semibold))
                .buttonStyle(.bordered)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Shown above saved content when the latest version couldn't be loaded.
struct SavedInformationLine: View {
    let fontSize: Double

    var body: some View {
        Label("Couldn't refresh. Showing saved information.", systemImage: "exclamationmark.icloud")
            .font(.system(size: fontSize - 3))
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
    }
}
