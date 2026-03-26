
import Foundation
import AVKit
import AVFoundation
import CoreMedia
import MediaPlayer
import Combine

@MainActor
class AudioPlayerViewModel: ObservableObject {

    @Published var isPlaying = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 1
    @Published var playbackRate: Float = 1.0
    @Published var isLoading = true
    @Published var isScrubbing = false

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var statusCancellable: AnyCancellable?
    private var trackTitle: String = ""

    // MARK: - Setup

    func setup(url: URL, title: String) {
        trackTitle = title
        configureAudioSession()

        let player = AVPlayer(url: url)
        player.automaticallyWaitsToMinimizeStalling = true
        self.player = player

        setupDuration()
        observeStatus(player: player)
        setupRemoteControls()
        addTimeObserver()

        player.play()
        isPlaying = true
        updateNowPlaying()
    }

    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            #if DEBUG
            print("Audio session error:", error)
            #endif
        }
    }

    private func setupDuration() {
        guard let item = player?.currentItem else { return }
        Task {
            let durationTime = try? await item.asset.load(.duration)
            let seconds = CMTimeGetSeconds(durationTime ?? .zero)
            if seconds.isFinite && seconds > 0 {
                self.duration = seconds
                self.updateNowPlaying()
            }
        }
    }

    private func observeStatus(player: AVPlayer) {
        statusCancellable = player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                self?.isLoading = (status == .waitingToPlayAtSpecifiedRate)
            }
    }

    // MARK: - Controls

    func togglePlay() {
        guard let player = player else { return }
        if isPlaying {
            player.pause()
        } else {
            player.playImmediately(atRate: playbackRate)
        }
        isPlaying.toggle()
        updateNowPlaying()
    }

    func setPlaybackRate(_ rate: Double) {
        playbackRate = Float(rate)
        player?.rate = isPlaying ? playbackRate : 0
    }

    func seek(to time: Double) {
        let cmTime = CMTime(seconds: time, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        player?.seek(to: cmTime)
        updateNowPlaying()
    }

    func seek(by seconds: Double) {
        let newTime = max(0, min(currentTime + seconds, duration))
        currentTime = newTime
        seek(to: newTime)
    }

    // MARK: - Time Observer

    private func addTimeObserver() {
        guard let player = player else { return }
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self else { return }
            Task { @MainActor in
                guard !self.isScrubbing else { return }
                self.currentTime = time.seconds
                self.updateNowPlaying()
            }
        }
    }

    private func removeTimeObserver() {
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
            timeObserver = nil
        }
    }

    // MARK: - Remote Controls

    private func setupRemoteControls() {
        let cmd = MPRemoteCommandCenter.shared()

        cmd.playCommand.removeTarget(nil)
        cmd.pauseCommand.removeTarget(nil)
        cmd.changePlaybackPositionCommand.removeTarget(nil)
        cmd.skipBackwardCommand.removeTarget(nil)
        cmd.skipForwardCommand.removeTarget(nil)

        cmd.playCommand.addTarget { [weak self] _ in
            self?.player?.play()
            self?.isPlaying = true
            self?.updateNowPlaying()
            return .success
        }

        cmd.pauseCommand.addTarget { [weak self] _ in
            self?.player?.pause()
            self?.isPlaying = false
            self?.updateNowPlaying()
            return .success
        }

        cmd.skipBackwardCommand.preferredIntervals = [15]
        cmd.skipBackwardCommand.isEnabled = true
        cmd.skipBackwardCommand.addTarget { [weak self] _ in
            self?.seek(by: -15)
            return .success
        }

        cmd.skipForwardCommand.preferredIntervals = [15]
        cmd.skipForwardCommand.isEnabled = true
        cmd.skipForwardCommand.addTarget { [weak self] _ in
            self?.seek(by: 15)
            return .success
        }

        cmd.changePlaybackPositionCommand.isEnabled = true
        cmd.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            self?.seek(to: event.positionTime)
            return .success
        }
    }

    // MARK: - Now Playing

    private func updateNowPlaying() {
        let info: [String: Any] = [
            MPMediaItemPropertyTitle: trackTitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused
    }

    // MARK: - Cleanup

    func cleanup() {
        player?.pause()
        removeTimeObserver()
        statusCancellable?.cancel()
        player = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil

        let cmd = MPRemoteCommandCenter.shared()
        cmd.playCommand.removeTarget(nil)
        cmd.pauseCommand.removeTarget(nil)
        cmd.changePlaybackPositionCommand.removeTarget(nil)
        cmd.skipBackwardCommand.removeTarget(nil)
        cmd.skipForwardCommand.removeTarget(nil)
    }
}
