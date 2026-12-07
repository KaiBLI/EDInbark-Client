import AVFoundation
import MediaPlayer
import Observation
import UIKit

/// Plays a service's AAC stream with AVPlayer, follows its live events (DL, slideshow)
/// and drives the lock screen / Control Center (Now Playing, remote commands).
@MainActor
@Observable
final class Player {
    private(set) var station: Station?
    /// the list next / previous step through
    private(set) var stations: [Station] = []
    /// the user wants audio: reconnects until stopped
    private(set) var isActive = false
    private(set) var isPlaying = false
    private(set) var isBuffering = false
    private(set) var error: String?
    private(set) var dynamicLabel: DynamicLabel?
    private(set) var slide: UIImage?
    private(set) var sourceStatus: SourceStatus?

    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var api: APIClient?
    @ObservationIgnored private var eventsTask: Task<Void, Never>?
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var retryDelay: Duration = .seconds(1)
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var timeControlObservation: NSKeyValueObservation?
    @ObservationIgnored private var itemObservation: NSKeyValueObservation?

    private static let retryMin: Duration = .seconds(1)
    private static let retryMax: Duration = .seconds(30)

    init() {
        observePlayer()
        observeAudioSession()
        setupRemoteCommands()
    }

    // MARK: - Public

    /// Server changed: stop, the current station belongs to the old server
    func configure(api: APIClient?) {
        guard api != self.api else { return }
        self.api = api
        stop()
        station = nil
        stations = []
        updateNowPlaying()
    }

    func play(_ station: Station? = nil, in list: [Station]? = nil) {
        if let list { stations = list }
        if let station, station != self.station {
            self.station = station
            dynamicLabel = nil
            slide = nil
            sourceStatus = nil
            restartEvents()
        } else if eventsTask == nil {
            restartEvents()
        }
        guard self.station != nil else { return }

        isActive = true
        error = nil
        retryDelay = Self.retryMin
        activateAudioSession()
        startStream()
        updateNowPlaying()
    }

    func stop() {
        isActive = false
        retryTask?.cancel()
        eventsTask?.cancel()
        eventsTask = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        itemObservation = nil
        isPlaying = false
        isBuffering = false
        updateNowPlaying()
    }

    func toggle() {
        isActive ? stop() : play()
    }

    func next() { step(1) }
    func previous() { step(-1) }

    /// DL+ title / artist if signalled, the plain DL text otherwise
    var nowPlaying: (title: String, artist: String) {
        guard let station else { return ("", "") }
        let tags = dynamicLabel?.dlPlus ?? []
        func tag(_ kind: String) -> String? { tags.first { $0.kind == kind }?.value }
        if let title = tag("ITEM_TITLE") {
            return (title, tag("ITEM_ARTIST") ?? station.label)
        }
        if let label = dynamicLabel?.label, !label.isEmpty {
            return (label, station.label)
        }
        return (station.label, station.ensembleLabel)
    }

    var statusText: String {
        if let error { return error }
        if sourceStatus?.state == "disconnected" { return "Server lost the broadcast source" }
        if isActive && isBuffering { return "Connecting…" }
        return dynamicLabel?.label ?? station?.ensembleLabel ?? ""
    }

    // MARK: - Stream

    private func step(_ delta: Int) {
        guard !stations.isEmpty else { return }
        let index = stations.firstIndex { $0 == station } ?? 0
        play(stations[(index + delta + stations.count) % stations.count])
    }

    private func startStream() {
        guard let station else { return }
        guard let api else {
            error = "No server set"
            return
        }
        retryTask?.cancel()

        // a live stream is always (re)connected, never resumed from an old buffer
        let item = AVPlayerItem(url: api.streamURL(for: station))
        itemObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.streamLost() }
        }
        player.replaceCurrentItem(with: item)
        isBuffering = true
        player.play()
    }

    private func streamLost() {
        guard isActive else { return }
        isPlaying = false
        isBuffering = true
        error = "Connection lost, reconnecting…"

        retryTask?.cancel()
        let delay = retryDelay
        retryDelay = min(retryDelay * 2, Self.retryMax)
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.startStream()
        }
    }

    private func timeControlChanged(_ status: AVPlayer.TimeControlStatus) {
        switch status {
        case .playing:
            isPlaying = true
            isBuffering = false
            error = nil
            retryDelay = Self.retryMin
        case .waitingToPlayAtSpecifiedRate:
            isBuffering = true
        case .paused:
            isPlaying = false
        @unknown default:
            break
        }
        updateNowPlaying()
    }

    private func observePlayer() {
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let status = player.timeControlStatus
            Task { @MainActor in self?.timeControlChanged(status) }
        }

        // a live stream "ends" or fails when the connection drops
        let center = NotificationCenter.default
        for name in [AVPlayerItem.failedToPlayToEndTimeNotification, AVPlayerItem.didPlayToEndTimeNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.streamLost() }
            })
        }
    }

    // MARK: - Audio session

    private func activateAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, policy: .longFormAudio)
            try session.setActive(true)
        } catch {
            self.error = "Audio session: \(error.localizedDescription)"
        }
    }

    private func observeAudioSession() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let options = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            Task { @MainActor in self?.interruption(type: type, options: options) }
        })
    }

    /// e.g. a phone call: stop, and reconnect afterwards if the system says so
    private func interruption(type: UInt?, options: UInt?) {
        guard let type, let kind = AVAudioSession.InterruptionType(rawValue: type) else { return }
        switch kind {
        case .began:
            isPlaying = false
        case .ended:
            let shouldResume = options.map {
                AVAudioSession.InterruptionOptions(rawValue: $0).contains(.shouldResume)
            } ?? false
            if isActive && shouldResume {
                activateAudioSession()
                startStream()
            } else if isActive {
                stop()
            }
        @unknown default:
            break
        }
    }

    // MARK: - Events (DL, slideshow)

    private func restartEvents() {
        eventsTask?.cancel()
        eventsTask = nil
        guard let station, let api else { return }

        eventsTask = Task { [weak self] in
            var delay: Duration = .seconds(1)
            while !Task.isCancelled {
                do {
                    for try await event in api.events(for: station) {
                        delay = .seconds(1)
                        self?.handle(event, for: station)
                    }
                } catch {
                    // connection dropped: reconnect below
                }
                try? await Task.sleep(for: delay)
                delay = min(delay * 2, .seconds(30))
            }
        }
    }

    private func handle(_ event: ServerEvent, for station: Station) {
        guard station == self.station else { return }
        switch event {
        case .status(let status):
            sourceStatus = status
        case .dynamicLabel(let label):
            dynamicLabel = label
            updateNowPlaying()
        case .slide(let slide):
            loadSlide(slide, for: station)
        }
    }

    private func loadSlide(_ slide: Slide, for station: Station) {
        guard let api else { return }
        let url = api.slideURL(for: station, md5: slide.md5)
        Task { [weak self] in
            guard let result = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: result.0),
                  let self, self.station == station
            else { return }
            self.slide = image
            self.updateNowPlaying()
        }
    }

    // MARK: - Lock screen

    private func updateNowPlaying() {
        let center = MPNowPlayingInfoCenter.default()
        guard let station else {
            center.nowPlayingInfo = nil
            return
        }

        let (title, artist) = nowPlaying
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: artist,
            MPMediaItemPropertyAlbumTitle: station.ensembleLabel,
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        if let slide {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: slide.size) { _ in slide }
        }
        center.nowPlayingInfo = info
    }

    private func setupRemoteCommands() {
        let commands = MPRemoteCommandCenter.shared()

        func handle(_ command: MPRemoteCommand, _ action: @escaping @MainActor (Player) -> Void) {
            command.isEnabled = true
            command.addTarget { [weak self] _ in
                guard let self else { return .commandFailed }
                MainActor.assumeIsolated { action(self) }
                return .success
            }
        }

        handle(commands.playCommand) { $0.play() }
        handle(commands.pauseCommand) { $0.stop() }
        handle(commands.stopCommand) { $0.stop() }
        handle(commands.togglePlayPauseCommand) { $0.toggle() }
        handle(commands.nextTrackCommand) { $0.next() }
        handle(commands.previousTrackCommand) { $0.previous() }
    }
}
