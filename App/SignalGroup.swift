//
//  SignalGroup.swift
//  App
//
//  Created by John Hanna on 3/21/26.
//
import SwiftUI

struct SignalGroup: View {
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @State private var showAlert = false

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {

                // MARK: Icon
                ZStack {
                    Circle()
                        .fill(Color(.secondarySystemBackground))
                        .frame(width: 120, height: 120)
                        .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 4)

                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.blue)
                }
                .padding(.top, 40)

                // MARK: Text
                VStack(spacing: 8) {
                    Text("Church Signal Group")
                        .font(.system(size: appFontSize + 6, weight: .bold))
                        .multilineTextAlignment(.center)

                    Text("Join our Signal group to stay connected with church announcements and community updates.")
                        .font(.system(size: appFontSize - 1))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                // MARK: Join Button
                Button(action: { showAlert = true }) {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.system(size: appFontSize + 2))
                        Text("Join the St. Julitta Signal Group")
                            .font(.system(size: appFontSize, weight: .semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundColor(.white)
                    .padding(.vertical, 14)
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.blue)
                    )
                    .shadow(color: .blue.opacity(0.35), radius: 8, x: 0, y: 4)
                }
                .padding(.horizontal, 24)
                .alert("Open Signal?", isPresented: $showAlert) {
                    Button("Cancel", role: .cancel) { }
                    Button("Open") { openSignalGroup() }
                } message: {
                    Text("This will open the Signal app to join the church group.")
                }

                Spacer()

                // MARK: Address
                VStack(spacing: 4) {
                    Text("St. Julitta Coptic Orthodox Church")
                        .font(.system(size: appFontSize - 2, weight: .semibold))
                        .foregroundColor(.secondary)
                    Text("Pearland, TX")
                        .font(.system(size: appFontSize - 2))
                        .foregroundColor(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding(.bottom, 24)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Signal Group")
        .navigationBarTitleDisplayMode(.inline)
    }
}

func openSignalGroup() {
    if let url = URL(string: "https://signal.group/#CjQKID1qlPy127u1DpsgKY_09WqcIgbBdFehYg8NemjSkP_KEhBIk5ViDKSMmMoYhFPUv7Ys") {
        UIApplication.shared.open(url)
    }
}
