//
//  SundaySchool.swift
//  App
//
//  Created by John Hanna on 3/20/26.
//
import SwiftUI
struct SundaySchool: View {
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @State private var showAlert = false
    var body: some View {
        Image("hg")
            .resizable()
            .scaledToFit()
            .frame(maxWidth: 300, maxHeight: 300)
            .cornerRadius(16)
            .shadow(color: Color.black.opacity(0.4), radius: 10, x: 0, y: 5)
            .padding(.top, 20)
        Text("Contact one of the Sunday school servants to make an account")
            .font(.system(size: appFontSize))
        
        Button(action: { showAlert = true }) {
            HStack(spacing: 8) {
                Text("St. Julitta Sunday School")
                    .font(.system(size: appFontSize, weight: .semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .foregroundColor(.white)
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.blue)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.2), radius: 6, x: 0, y: 3)
        }
        .padding(.horizontal)

        .alert("Open Website?", isPresented: $showAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Open") {
                openSundaySchool()
            }
        } message: {
            Text("This will open the Sunday School website in your browser.")
        }
    }
}
func openSundaySchool() {
    if let url = URL(string:
        "https://stjulittacopticyouth.church/") {
        UIApplication.shared.open(url)
    }
}
    
