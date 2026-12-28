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
    @Published var trackFinished = false
    @Published var sleepTimeRemaining: TimeInterval = 0

    private var sleepTimer: Timer?
    private var player: AVPlayer?
    private var timeObserver: Any?
    private var playbackEndObserver: NSObjectProtocol?
    private var statusCancellable: AnyCancellable?
    private var trackTitle: String = ""
    private var fileID: String = ""

    // MARK: - Setup

    func setup(url: URL, title: String, fileID: String) {
        trackTitle = title
        self.fileID = fileID
        trackFinished = false
        configureAudioSession()

        let player = AVPlayer(url: url)
        player.automaticallyWaitsToMinimizeStalling = true
        self.player = player

        setupDuration()
        observeStatus(player: player)
        setupRemoteControls()
        addTimeObserver()
        observePlaybackEnd()

        let savedTime = UserDefaults.standard.double(forKey: "playpos_\(fileID)")
        if savedTime > 0 {
            player.seek(to: CMTime(seconds: savedTime, preferredTimescale: CMTimeScale(NSEC_PER_SEC)))
            currentTime = savedTime
        }

        player.play()
        isPlaying = true
        updateNowPlaying()
    }

    func loadTrack(url: URL, title: String, fileID: String) {
        savePosition()
        removeTimeObserver()
        removePlaybackEndObserver()

        trackTitle = title
        self.fileID = fileID
        trackFinished = false
        currentTime = 0
        duration = 1

        player?.replaceCurrentItem(with: AVPlayerItem(url: url))

        setupDuration()
        addTimeObserver()
        observePlaybackEnd()

        let savedTime = UserDefaults.standard.double(forKey: "playpos_\(fileID)")
        if savedTime > 0 {
            player?.seek(to: CMTime(seconds: savedTime, preferredTimescale: CMTimeScale(NSEC_PER_SEC)))
            currentTime = savedTime
        }

        player?.playImmediately(atRate: playbackRate)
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
            // The track may have changed while this was loading.
            guard item === self.player?.currentItem else { return }
            if seconds.isFinite && seconds > 0 {
                self.duration = seconds
                self.updateNowPlaying()
            }
        }
    }

    private func removePlaybackEndObserver() {
        if let playbackEndObserver {
            NotificationCenter.default.removeObserver(playbackEndObserver)
            self.playbackEndObserver = nil
        }
    }

    private func observePlaybackEnd() {
        removePlaybackEndObserver()
        playbackEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player?.currentItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPlaying = false
                self.trackFinished = true
                if !self.fileID.isEmpty {
                    UserDefaults.standard.removeObject(forKey: "playpos_\(self.fileID)")
                }
            }
        }
    }

    private func observeStatus(player: AVPlayer) {
        statusCancellable = player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                self.isLoading = (status == .waitingToPlayAtSpecifiedRate)
                // Follow the player, so a phone call or unplugged headphones shows as paused.
                let playing = status != .paused
                if self.isPlaying != playing {
                    self.isPlaying = playing
                    self.updateNowPlaying()
                }
            }
    }

    /// Remembers where to resume. A finished track starts over next time instead of
    /// reopening at its last second (which would skip straight to the next track).
    private func savePosition() {
        guard !fileID.isEmpty else { return }
        let key = "playpos_\(fileID)"
        if trackFinished || (duration > 10 && currentTime >= duration - 3) {
            UserDefaults.standard.removeObject(forKey: key)
        } else {
            UserDefaults.standard.set(currentTime, forKey: key)
        }
    }

    // MARK: - Controls

    func togglePlay() {
        guard let player else { return }
        if trackFinished {
            trackFinished = false
            currentTime = 0
            player.seek(to: .zero)
        }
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
        trackFinished = false
        currentTime = time
        player?.seek(to: CMTime(seconds: time, preferredTimescale: CMTimeScale(NSEC_PER_SEC)))
        updateNowPlaying()
    }

    func seek(by seconds: Double) {
        // Until the real length has loaded, `duration` is a placeholder of 1 second;
        // clamping to it would throw the listener back to the start.
        let end = duration > 1 ? duration : .infinity
        let newTime = max(0, min(currentTime + seconds, end))
        currentTime = newTime
        seek(to: newTime)
    }

    // MARK: - Time Observer

    private func addTimeObserver() {
        guard let player else { return }
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self else { return }
            Task { @MainActor in
                guard !self.isScrubbing, time.seconds.isFinite else { return }
                self.currentTime = time.seconds
                self.updateNowPlaying()
                self.savePosition()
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
            guard let self else { return .commandFailed }
            if !self.isPlaying { self.togglePlay() } // also restarts a finished track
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
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: trackTitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0
        ]
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused
    }

    // MARK: - Sleep Timer

    func setSleepTimer(minutes: Int) {
        cancelSleepTimer()
        guard minutes > 0 else { return }
        sleepTimeRemaining = TimeInterval(minutes * 60)
        sleepTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.sleepTimeRemaining -= 1
                if self.sleepTimeRemaining <= 0 {
                    self.player?.pause()
                    self.isPlaying = false
                    self.updateNowPlaying()
                    self.cancelSleepTimer()
                }
            }
        }
    }

    func cancelSleepTimer() {
        sleepTimer?.invalidate()
        sleepTimer = nil
        sleepTimeRemaining = 0
    }

    // MARK: - Cleanup

    func cleanup() {
        player?.pause()
        cancelSleepTimer()
        savePosition()
        removeTimeObserver()
        removePlaybackEndObserver()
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
