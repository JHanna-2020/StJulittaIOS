//
//  AudioPlayerView.swift
//  App
//
//  Created by John Hanna on 3/20/26.
//
import SwiftUI
import MediaPlayer

struct AudioPlayerView: View {
    let file: DriveFile
    let appFontSize: Double

    @StateObject private var vm = AudioPlayerViewModel()

    private var trackTitle: String {
        (file.name as NSString).deletingPathExtension
    }

    private var streamURL: URL? {
        URL(string: "https://drive.google.com/uc?export=download&id=\(file.id)")
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            ZStack {
                if isLandscape {
                    // MARK: Landscape Layout
                    HStack(spacing: 32) {
                        // Album Art
                        ZStack {
                            RoundedRectangle(cornerRadius: 20)
                                .fill(Color(.secondarySystemBackground))
                                .frame(width: 140, height: 140)
                                .shadow(color: .black.opacity(0.12), radius: 12, x: 0, y: 6)
                            Image(systemName: "music.note")
                                .font(.system(size: 52, weight: .thin))
                                .foregroundColor(.blue.opacity(0.5))
                        }

                        // Controls
                        VStack(spacing: 16) {
                            Text(trackTitle)
                                .font(.system(size: appFontSize, weight: .semibold))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)

                            VStack(spacing: 4) {
                                Slider(
                                    value: $vm.currentTime,
                                    in: 0...max(vm.duration, 1),
                                    onEditingChanged: { editing in
                                        vm.isScrubbing = editing
                                        if !editing { vm.seek(to: vm.currentTime) }
                                    }
                                )
                                .tint(.blue)
                                HStack {
                                    Text(formatTime(vm.currentTime))
                                    Spacer()
                                    Text(formatTime(vm.duration))
                                }
                                .font(.caption)
                                .foregroundColor(.secondary)
                            }

                            HStack(spacing: 44) {
                                Button { vm.seek(by: -15) } label: {
                                    Image(systemName: "gobackward.15")
                                        .font(.title2)
                                        .foregroundColor(.primary)
                                }
                                Button { vm.togglePlay() } label: {
                                    ZStack {
                                        Circle()
                                            .fill(Color.blue)
                                            .frame(width: 58, height: 58)
                                            .shadow(color: .blue.opacity(0.35), radius: 8, x: 0, y: 4)
                                        Image(systemName: vm.isPlaying ? "pause.fill" : "play.fill")
                                            .font(.title2)
                                            .foregroundColor(.white)
                                            .offset(x: vm.isPlaying ? 0 : 2)
                                    }
                                }
                                Button { vm.seek(by: 15) } label: {
                                    Image(systemName: "goforward.15")
                                        .font(.title2)
                                        .foregroundColor(.primary)
                                }
                            }

                            HStack(spacing: 6) {
                                ForEach([0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                                    let selected = vm.playbackRate == Float(rate)
                                    Button { vm.setPlaybackRate(rate) } label: {
                                        Text(rate == 1.0 ? "1×" : String(format: "%.2g×", rate))
                                            .font(.system(size: appFontSize * 0.75, weight: selected ? .semibold : .regular))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(selected ? Color.blue : Color(.secondarySystemBackground))
                                            .foregroundColor(selected ? .white : .primary)
                                            .cornerRadius(8)
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 32)
                    .frame(maxHeight: .infinity)
                } else {
                    // MARK: Portrait Layout
                    VStack(spacing: 28) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 24)
                                .fill(Color(.secondarySystemBackground))
                                .frame(width: 220, height: 220)
                                .shadow(color: .black.opacity(0.12), radius: 16, x: 0, y: 8)
                            Image(systemName: "music.note")
                                .font(.system(size: 80, weight: .thin))
                                .foregroundColor(.blue.opacity(0.5))
                        }
                        .padding(.top, 8)

                        Text(trackTitle)
                            .font(.system(size: appFontSize, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(.horizontal, 24)

                        VStack(spacing: 4) {
                            Slider(
                                value: $vm.currentTime,
                                in: 0...max(vm.duration, 1),
                                onEditingChanged: { editing in
                                    vm.isScrubbing = editing
                                    if !editing { vm.seek(to: vm.currentTime) }
                                }
                            )
                            .tint(.blue)
                            HStack {
                                Text(formatTime(vm.currentTime))
                                Spacer()
                                Text(formatTime(vm.duration))
                            }
                            .font(.caption)
                            .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 24)

                        HStack(spacing: 52) {
                            Button { vm.seek(by: -15) } label: {
                                Image(systemName: "gobackward.15")
                                    .font(.title2)
                                    .foregroundColor(.primary)
                            }
                            Button { vm.togglePlay() } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color.blue)
                                        .frame(width: 68, height: 68)
                                        .shadow(color: .blue.opacity(0.35), radius: 8, x: 0, y: 4)
                                    Image(systemName: vm.isPlaying ? "pause.fill" : "play.fill")
                                        .font(.title2)
                                        .foregroundColor(.white)
                                        .offset(x: vm.isPlaying ? 0 : 2)
                                }
                            }
                            Button { vm.seek(by: 15) } label: {
                                Image(systemName: "goforward.15")
                                    .font(.title2)
                                    .foregroundColor(.primary)
                            }
                        }

                        HStack(spacing: 6) {
                            ForEach([0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                                let selected = vm.playbackRate == Float(rate)
                                Button { vm.setPlaybackRate(rate) } label: {
                                    Text(rate == 1.0 ? "1×" : String(format: "%.2g×", rate))
                                        .font(.system(size: appFontSize * 0.8, weight: selected ? .semibold : .regular))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(selected ? Color.blue : Color(.secondarySystemBackground))
                                        .foregroundColor(selected ? .white : .primary)
                                        .cornerRadius(8)
                                }
                            }
                        }

                        Spacer()
                    }
                }

                // MARK: Loading Overlay
                if vm.isLoading {
                    Color(.systemBackground).opacity(0.55)
                        .ignoresSafeArea()
                    ProgressView("Loading…")
                        .padding(20)
                        .background(.regularMaterial)
                        .cornerRadius(14)
                }
            }
        }
        .navigationTitle("Now Playing")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let url = streamURL {
                vm.setup(url: url, title: trackTitle)
            }
        }
        .onDisappear { vm.cleanup() }
    }

    private func formatTime(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
