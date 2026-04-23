import SwiftUI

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
                if let link = URL(string: url) {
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
