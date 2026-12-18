import SwiftUI

/// Church newsletters from a shared Google Drive folder, newest first.
/// PDFs open in the in-app viewer; subfolders (e.g. one per year) can be browsed.
struct Newsletters: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16

    var body: some View {
        DriveFolderView(
            folderID: Config.newslettersFolder,
            title: "Newsletters",
            appFontSize: appFontSize,
            newestFirst: true
        )
    }
}

#Preview {
    NavigationStack {
        Newsletters()
    }
}
