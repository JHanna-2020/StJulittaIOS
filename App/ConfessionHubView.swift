import SwiftUI

struct ConfessionHubView: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "cross.circle.fill")
                        .font(.system(size: appFontSize + 10))
                        .foregroundColor(.indigo)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Confession")
                            .font(.system(size: appFontSize + 1, weight: .bold))
                            .foregroundColor(.primary)
                        Text("Book a time, or use the guides to prepare your heart.")
                            .font(.system(size: appFontSize - 1))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(4)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(16)
                .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
                    NavigationLink { ConfessionsView() } label: {
                        GridItemView(image: "calendar.badge.clock", title: "Book Confession",
                                     fontSize: appFontSize, isSystemImage: true, iconColor: .indigo)
                    }
                    NavigationLink { ConfessionGuideView() } label: {
                        GridItemView(image: "list.bullet.clipboard", title: "Confession Guide",
                                     fontSize: appFontSize, isSystemImage: true, iconColor: .mint)
                    }
                    NavigationLink { KidsConfessionGuideView() } label: {
                        GridItemView(image: "star.fill", title: "Kids Guide",
                                     fontSize: appFontSize, isSystemImage: true,
                                     iconColor: Color(red: 0.95, green: 0.65, blue: 0.10))
                    }
                }
            }
            .padding(20)
        }
        .background(Color(UIColor.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Confession")
                    .font(.system(size: appFontSize, weight: .semibold))
            }
        }
    }
}
