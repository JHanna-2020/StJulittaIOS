//
//  AudioPlayerView.swift
//  App
//
//  Created by John Hanna on 3/20/26.
//
import SwiftUI
import MediaPlayer

struct AudioPlayerView: View {
    let files: [DriveFile]
    let startIndex: Int
    let appFontSize: Double

    @StateObject private var vm = AudioPlayerViewModel()
    @State private var currentIndex: Int
    @State private var showSleepPicker = false

    init(file: DriveFile, appFontSize: Double) {
        self.files = [file]
        self.startIndex = 0
        self.appFontSize = appFontSize
        _currentIndex = State(initialValue: 0)
    }

    init(files: [DriveFile], startIndex: Int, appFontSize: Double) {
        self.files = files
        self.startIndex = startIndex
        self.appFontSize = appFontSize
        _currentIndex = State(initialValue: startIndex)
    }

    private var currentFile: DriveFile { files[currentIndex] }

    private var trackTitle: String {
        (currentFile.name as NSString).deletingPathExtension
    }

    private var streamURL: URL? {
        URL(string: "https://drive.google.com/uc?export=download&id=\(currentFile.id)")
    }

    private var hasPrevious: Bool { currentIndex > 0 }
    private var hasNext: Bool { currentIndex < files.count - 1 }

    private func playPrevious() {
        guard hasPrevious else { return }
        currentIndex -= 1
        loadCurrent()
    }

    private func playNext() {
        guard hasNext else { return }
        currentIndex += 1
        loadCurrent()
    }

    private func loadCurrent() {
        if let url = streamURL {
            vm.loadTrack(url: url, title: trackTitle, fileID: currentFile.id)
        }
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

                        HStack(spacing: 36) {
                            Button { playPrevious() } label: {
                                Image(systemName: "backward.fill")
                                    .font(.title2)
                                    .foregroundColor(hasPrevious ? .primary : .secondary.opacity(0.4))
                            }
                            .disabled(!hasPrevious)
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
                            Button { playNext() } label: {
                                Image(systemName: "forward.fill")
                                    .font(.title2)
                                    .foregroundColor(hasNext ? .primary : .secondary.opacity(0.4))
                            }
                            .disabled(!hasNext)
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

                        SleepTimerButton(vm: vm, fontSize: appFontSize, showPicker: $showSleepPicker)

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
                vm.setup(url: url, title: trackTitle, fileID: currentFile.id)
            }
        }
        .onDisappear { vm.cleanup() }
        .onChange(of: vm.trackFinished) { finished in
            if finished && hasNext { playNext() }
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

// MARK: - Sleep Timer Button

private struct SleepTimerButton: View {
    @ObservedObject var vm: AudioPlayerViewModel
    let fontSize: Double
    @Binding var showPicker: Bool

    private let options = [5, 15, 30, 45, 60]

    private var label: String {
        if vm.sleepTimeRemaining > 0 {
            let mins = Int(vm.sleepTimeRemaining) / 60
            let secs = Int(vm.sleepTimeRemaining) % 60
            return mins > 0 ? "\(mins)m \(secs)s" : "\(secs)s"
        }
        return "Sleep Timer"
    }

    var body: some View {
        Button { showPicker = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: fontSize - 2))
                Text(label)
                    .font(.system(size: fontSize - 2, weight: .medium))
            }
            .foregroundColor(vm.sleepTimeRemaining > 0 ? .white : .secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(vm.sleepTimeRemaining > 0 ? Color.blue : Color(.secondarySystemBackground))
            .cornerRadius(10)
        }
        .confirmationDialog("Stop playback after…", isPresented: $showPicker, titleVisibility: .visible) {
            ForEach(options, id: \.self) { mins in
                Button("\(mins) minutes") { vm.setSleepTimer(minutes: mins) }
            }
            if vm.sleepTimeRemaining > 0 {
                Button("Cancel Timer", role: .destructive) { vm.cancelSleepTimer() }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}
