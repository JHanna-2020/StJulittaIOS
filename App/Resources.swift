import SwiftUI
struct ResourcesView: View {
    @State private var resources: [Resource] = []

    var body: some View {
        List(resources) { resource in
            VStack(alignment: .leading) {
                Text(resource.title)
                    .font(.headline)

                Button(resource.url) {
                    if let url = URL(string: resource.url) {
                        UIApplication.shared.open(url)
                    }
                }
            }
        }
        .onAppear {
            resources = loadResources()
        }
        .navigationTitle("Resources")
    }
}
