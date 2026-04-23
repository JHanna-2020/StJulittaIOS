//
//  Socials.swift
//  App
//
//  Created by John Hanna on 4/23/26.
//

import SwiftUI

private struct SocialLink {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let url: String
}

struct Socials: View {
    @AppStorage("appFontSize") var appFontSize: Double = 16

    private let links: [SocialLink] = [
        SocialLink(title: "YouTube",   subtitle: "Watch our sermons & recordings", icon: "play.rectangle.fill", color: .red,    url: "https://www.youtube.com/@st.julittacopticorthodoxch7185"),
        SocialLink(title: "Facebook",  subtitle: "Like our page for updates",       icon: "hand.thumbsup.fill",  color: .blue,   url: "https://www.facebook.com/StJulittaPearland"),
        SocialLink(title: "Instagram", subtitle: "Follow us on Instagram",          icon: "camera.fill",         color: .purple, url: "https://www.instagram.com/st.julittachurchpearlandtx/"),
        SocialLink(title: "Website",   subtitle: "Visit our church website",        icon: "globe",               color: .teal,   url: "https://www.stjulittapearland.org"),
        SocialLink(title: "Diocese",   subtitle: "Coptic Orthodox Diocese of the Southern US", icon: "cross.fill", color: .orange, url: "https://suscopts.org/"),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {

                // MARK: Icon
                ZStack {
                    Circle()
                        .fill(Color(.secondarySystemBackground))
                        .frame(width: 120, height: 120)
                        .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 4)

                    Image(systemName: "person.3.fill")
                        .font(.system(size: 44))
                        .foregroundColor(.accentColor)
                }
                .padding(.top, 40)

                VStack(spacing: 8) {
                    Text("Stay Connected")
                        .font(.system(size: appFontSize + 6, weight: .bold))
                        .multilineTextAlignment(.center)

                    Text("Follow St. Julitta on social media")
                        .font(.system(size: appFontSize - 1))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                // MARK: Links
                VStack(spacing: 14) {
                    ForEach(links, id: \.title) { link in
                        SocialLinkRow(link: link, fontSize: appFontSize)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Social Media")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SocialLinkRow: View {
    let link: SocialLink
    let fontSize: Double

    var body: some View {
        Button {
            if let url = URL(string: link.url) {
                UIApplication.shared.open(url)
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: link.icon)
                    .font(.system(size: fontSize))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(link.color)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 2) {
                    Text(link.title)
                        .font(.system(size: fontSize, weight: .semibold))
                        .foregroundColor(.primary)
                    Text(link.subtitle)
                        .font(.system(size: fontSize - 3))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.caption)
                    .foregroundColor(Color(.tertiaryLabel))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(14)
            .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
}
