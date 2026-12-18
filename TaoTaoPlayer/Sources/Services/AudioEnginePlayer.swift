import Foundation
import AVFoundation
import MediaPlayer
import UIKit
import Combine

@MainActor
final class AudioEnginePlayer: ObservableObject {
    @Published private(set) var queue: [AudioTrack] = []
    @Published private(set) var currentIndex: Int?
    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published var playbackRate: Float {
        didSet {
            let clamped = min(2.0, max(0.5, playbackRate))
            if playbackRate != clamped {
                playbackRate = clamped
                return
            }
            timePitchNode.rate = clamped
            PersistenceStore.shared.playbackRate = clamped
            updateNowPlayingPlaybackState()
        }
    }
    @Published var playMode: PlayMode {
        didSet {
            PersistenceStore.shared.playMode = playMode
            if playMode == .shuffle {
                rebuildShuffleOrder(keepingCurrent: true)
            }
        }
    }
    @Published var skipSettings: SkipSettings {
        didSet {
            PersistenceStore.shared.skipSettings = skipSettings
        }
    }
    @Published var eqSettings: EQSettings {
        didSet {
            PersistenceStore.shared.eqSettings = eqSettings
            applyEQSettings()
        }
    }

    @Published private(set) var sleepTimerTarget: SleepTimerTarget = .off
    @Published private(set) var sleepTimerRemainingSeconds: Int = 0
    @Published private(set) var currentArtwork: UIImage?
    @Published var errorMessage: String?

    var currentTrack: AudioTrack? {
        guard let idx = currentIndex, queue.indices.contains(idx) else { return nil }
        return queue[idx]
    }

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let timePitchNode = AVAudioUnitTimePitch()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 5)

    private var audioFile: AVAudioFile?
    private var connectedFormat: AVAudioFormat?
    private var sampleRate: Double = 44100
    private var totalFrames: AVAudioFramePosition = 0
    private var seekOffsetFrame: AVAudioFramePosition = 0

    private var scheduleToken = UUID()
    private var hasHandledCurrentTrackEnd = false
    private var bypassOutroForCurrentSeek = false
    private var needsRescheduleOnPlay = false
    private var isReconfiguringGraph = false
    private var wasPlayingBeforeInterruption = false

    private var progressTimer: Timer?
    private var sleepTimer: Timer?
    private var sleepEndDate: Date?
    private var lastPositionSaveDate: Date = .distantPast
    private var artworkTask: Task<Void, Never>?
    private var shuffledOrder: [Int] = []
    private var defaultLockScreenArtwork: UIImage?
    private var notificationTokens: [NSObjectProtocol] = []

    init() {
        self.playbackRate = PersistenceStore.shared.playbackRate
        self.playMode = PersistenceStore.shared.playMode
        self.skipSettings = PersistenceStore.shared.skipSettings
        self.eqSettings = PersistenceStore.shared.eqSettings

        setupAudioGraph()
        setupAudioSession()
        setupRemoteCommands()
        setupNotifications()
        applyEQSettings()
        startProgressTimer()
        defaultLockScreenArtwork = Self.makeFallbackArtwork()
    }

    deinit {
        progressTimer?.invalidate()
        sleepTimer?.invalidate()
        artworkTask?.cancel()
        notificationTokens.forEach { NotificationCenter.default.removeObserver($0) }
    }

    // MARK: - Graph & Session Setup

    private func setupAudioGraph() {
        engine.attach(playerNode)
        engine.attach(timePitchNode)
        engine.attach(eqNode)

        for (index, freq) in EQSettings.frequencies.enumerated() {
            let band = eqNode.bands[index]
            band.filterType = .parametric
            band.frequency = freq
            band.bandwidth = 1.0
            band.bypass = false
            band.gain = 0
        }

        timePitchNode.rate = playbackRate
        timePitchNode.pitch = 0
    }

    private func setupAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [])
            try session.setActive(true)
        } catch {
            errorMessage = "音频会话初始化失败：\(error.localizedDescription)"
        }
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.play()
            }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.pause()
            }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.togglePlayPause()
            }
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.nextTrack()
            }
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.previousTrack()
            }
            return .success
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            Task { @MainActor [weak self] in
                self?.seek(to: posEvent.positionTime)
            }
            return .success
        }
    }

    private func setupNotifications() {
        let t1 = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let userInfo = notification.userInfo,
                  let typeValue = userInfo[AVAudioSession.interruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
                return
            }
            let optionsValue = userInfo[AVAudioSession.interruptionOptionKey] as? UInt ?? 0
            Task { @MainActor [weak self] in
                self?.handleAudioInterruption(type: type, optionsRawValue: optionsValue)
            }
        }

        let t2 = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let userInfo = notification.userInfo,
                  let reasonValue = userInfo[AVAudioSession.routeChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else {
                return
            }
            Task { @MainActor [weak self] in
                if reason == .oldDeviceUnavailable {
                    self?.pause()
                }
            }
        }

        let t3 = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleEngineConfigurationChange()
            }
        }

        let t4 = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.saveCurrentTrackPosition()
            }
        }

        notificationTokens = [t1, t2, t3, t4]
    }

    private func handleAudioInterruption(type: AVAudioSession.InterruptionType, optionsRawValue: UInt) {
        switch type {
        case .began:
            wasPlayingBeforeInterruption = isPlaying
            if isPlaying {
                pause()
                needsRescheduleOnPlay = true
            }
        case .ended:
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRawValue)
            if wasPlayingBeforeInterruption && options.contains(.shouldResume) {
                wasPlayingBeforeInterruption = false
                play()
            } else {
                wasPlayingBeforeInterruption = false
            }
        @unknown default:
            break
        }
    }

    private func handleEngineConfigurationChange() {
        guard !isReconfiguringGraph else { return }
        if isPlaying {
            let resumeTime = currentTime
            needsRescheduleOnPlay = true
            seek(to: resumeTime, forcePlay: true)
        } else {
            needsRescheduleOnPlay = true
        }
    }

    // MARK: - Queue & Track Loading

    func restoreLastSession(from availableTracks: [AudioTrack]) {
        guard queue.isEmpty else { return }
        let trackMap = Dictionary(availableTracks.map { ($0.relativePath, $0) }, uniquingKeysWith: { first, _ in first })
        let savedPaths = PersistenceStore.shared.queuePaths
        var restoredQueue = savedPaths.compactMap { trackMap[$0] }
        if restoredQueue.isEmpty {
            restoredQueue = availableTracks
        }
        guard !restoredQueue.isEmpty else { return }

        queue = restoredQueue
        if playMode == .shuffle {
            rebuildShuffleOrder(keepingCurrent: false)
        }

        if let savedCurrent = PersistenceStore.shared.currentTrackPath,
           let idx = restoredQueue.firstIndex(where: { $0.relativePath == savedCurrent }) {
            loadTrack(at: idx, autoPlay: false)
        } else {
            loadTrack(at: 0, autoPlay: false)
        }
    }

    func playQueue(_ tracks: [AudioTrack], startingAt index: Int = 0) {
        guard !tracks.isEmpty, tracks.indices.contains(index) else { return }
        saveCurrentTrackPosition()
        queue = tracks
        PersistenceStore.shared.queuePaths = tracks.map { $0.relativePath }
        if playMode == .shuffle {
            rebuildShuffleOrder(keepingCurrent: false)
        }
        loadTrack(at: index, autoPlay: true)
    }

    func appendToQueue(_ tracks: [AudioTrack]) {
        let existing = Set(queue.map { $0.relativePath })
        let newTracks = tracks.filter { !existing.contains($0.relativePath) }
        guard !newTracks.isEmpty else { return }
        queue.append(contentsOf: newTracks)
        PersistenceStore.shared.queuePaths = queue.map { $0.relativePath }
        if playMode == .shuffle {
            rebuildShuffleOrder(keepingCurrent: true)
        }
        if currentIndex == nil {
            loadTrack(at: 0, autoPlay: false)
        }
    }

    func removeFromQueue(at offsets: IndexSet) {
        let removingCurrent = currentIndex.map { offsets.contains($0) } ?? false
        let currentPath = currentTrack?.relativePath

        for idx in offsets.sorted(by: >) {
            if queue.indices.contains(idx) {
                queue.remove(at: idx)
            }
        }
        PersistenceStore.shared.queuePaths = queue.map { $0.relativePath }

        if queue.isEmpty {
            stopCompletely()
            return
        }

        if removingCurrent {
            let nextIdx = min(offsets.first ?? 0, queue.count - 1)
            loadTrack(at: nextIdx, autoPlay: isPlaying)
        } else if let path = currentPath, let newIdx = queue.firstIndex(where: { $0.relativePath == path }) {
            currentIndex = newIdx
        }

        if playMode == .shuffle {
            rebuildShuffleOrder(keepingCurrent: true)
        }
    }

    func moveInQueue(from source: IndexSet, to destination: Int) {
        let currentPath = currentTrack?.relativePath
        queue.move(fromOffsets: source, toOffset: destination)
        PersistenceStore.shared.queuePaths = queue.map { $0.relativePath }
        if let path = currentPath, let newIdx = queue.firstIndex(where: { $0.relativePath == path }) {
            currentIndex = newIdx
        }
        if playMode == .shuffle {
            rebuildShuffleOrder(keepingCurrent: true)
        }
    }

    func syncAvailableTracks(_ availableTracks: [AudioTrack]) {
        let map = Dictionary(availableTracks.map { ($0.relativePath, $0) }, uniquingKeysWith: { first, _ in first })
        let currentPath = currentTrack?.relativePath
        let filtered = queue.compactMap { map[$0.relativePath] }
        if filtered.count != queue.count {
            let wasPlaying = isPlaying
            queue = filtered
            PersistenceStore.shared.queuePaths = filtered.map { $0.relativePath }
            if queue.isEmpty {
                stopCompletely()
            } else if let path = currentPath, let newIdx = queue.firstIndex(where: { $0.relativePath == path }) {
                currentIndex = newIdx
            } else {
                loadTrack(at: 0, autoPlay: wasPlaying)
            }
        }
    }

    func loadTrack(at index: Int, autoPlay: Bool, forceFromStart: Bool = false) {
        guard queue.indices.contains(index) else { return }

        saveCurrentTrackPosition()
        scheduleToken = UUID()
        playerNode.stop()
        isPlaying = false

        let track = queue[index]
        guard FileManager.default.fileExists(atPath: track.fileURL.path) else {
            errorMessage = "文件不存在：\(track.fileName)"
            return
        }

        do {
            let file = try AVAudioFile(forReading: track.fileURL)
            let format = file.processingFormat
            let rate = format.sampleRate
            let length = file.length

            audioFile = file
            sampleRate = rate > 0 ? rate : 44100
            totalFrames = length
            duration = sampleRate > 0 ? Double(length) / sampleRate : track.duration

            if connectedFormat != format {
                reconnectAudioGraph(with: format)
            }

            currentIndex = index
            PersistenceStore.shared.currentTrackPath = track.relativePath

            // Calculate initial resume or skip-intro start position
            var initialTime: TimeInterval = 0
            if !forceFromStart {
                let saved = PersistenceStore.shared.savedPosition(for: track.relativePath)
                if saved > 1.0 && saved < max(0, duration - 2.0) {
                    initialTime = saved
                }
            }
            if skipSettings.isEnabled && skipSettings.introSeconds > 0 && duration > 2.0 {
                let effectiveIntro = min(skipSettings.introSeconds, max(0, duration - 2.0))
                if initialTime < effectiveIntro {
                    initialTime = effectiveIntro
                }
            }

            bypassOutroForCurrentSeek = false
            currentTime = initialTime
            seekOffsetFrame = frameForTime(initialTime)

            try ensureAudioSessionAndEngineStarted()
            scheduleSegment(fromFrame: seekOffsetFrame, file: file)

            if autoPlay {
                playerNode.play()
                isPlaying = true
                needsRescheduleOnPlay = false
            } else {
                needsRescheduleOnPlay = false
            }

            errorMessage = nil
            loadMetadataAndArtwork(for: track)
            updateNowPlayingInfo()
        } catch {
            errorMessage = "无法播放《\(track.displayTitle)》：\(error.localizedDescription)"
            isPlaying = false
        }
    }

    private func reconnectAudioGraph(with format: AVAudioFormat) {
        isReconfiguringGraph = true
        defer { isReconfiguringGraph = false }

        if engine.isRunning {
            engine.pause()
        }
        engine.disconnectNodeOutput(playerNode)
        engine.disconnectNodeOutput(timePitchNode)
        engine.disconnectNodeOutput(eqNode)

        engine.connect(playerNode, to: timePitchNode, format: format)
        engine.connect(timePitchNode, to: eqNode, format: format)
        engine.connect(eqNode, to: engine.mainMixerNode, format: format)

        connectedFormat = format
        engine.prepare()
    }

    private func ensureAudioSessionAndEngineStarted() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio, options: [])
        try session.setActive(true)
        if !engine.isRunning {
            engine.prepare()
            try engine.start()
        }
    }

    private func scheduleSegment(fromFrame startFrame: AVAudioFramePosition, file: AVAudioFile) {
        let safeStart = max(0, min(startFrame, max(0, totalFrames - 1)))
        let remainingFrames = totalFrames - safeStart
        guard remainingFrames > 0 else {
            hasHandledCurrentTrackEnd = true
            return
        }

        let frameCount = AVAudioFrameCount(remainingFrames)
        let token = UUID()
        scheduleToken = token
        hasHandledCurrentTrackEnd = false

        playerNode.scheduleSegment(
            file,
            startingFrame: safeStart,
            frameCount: frameCount,
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.scheduleToken == token else { return }
                self.handleTrackDidFinishNaturally()
            }
        }
    }

    // MARK: - Playback Controls

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        guard let idx = currentIndex, queue.indices.contains(idx) else {
            if !queue.isEmpty {
                loadTrack(at: 0, autoPlay: true)
            }
            return
        }

        if audioFile == nil {
            loadTrack(at: idx, autoPlay: true)
            return
        }

        do {
            try ensureAudioSessionAndEngineStarted()
            if needsRescheduleOnPlay, let file = audioFile {
                needsRescheduleOnPlay = false
                scheduleToken = UUID()
                playerNode.stop()
                seekOffsetFrame = frameForTime(currentTime)
                scheduleSegment(fromFrame: seekOffsetFrame, file: file)
            }
            playerNode.play()
            isPlaying = true
            errorMessage = nil
            updateNowPlayingPlaybackState()
        } catch {
            errorMessage = "启动播放失败：\(error.localizedDescription)"
        }
    }

    func pause() {
        updateCurrentTimeFromNode()
        playerNode.pause()
        isPlaying = false
        saveCurrentTrackPosition()
        updateNowPlayingPlaybackState()
    }

    func stopCompletely() {
        scheduleToken = UUID()
        playerNode.stop()
        if engine.isRunning {
            engine.pause()
        }
        isPlaying = false
        audioFile = nil
        currentIndex = nil
        currentTime = 0
        duration = 0
        currentArtwork = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func seek(to targetTime: TimeInterval, forcePlay: Bool = false) {
        guard let file = audioFile else { return }

        let maxSeek = max(0, duration - 0.1)
        let clampedTime = min(maxSeek, max(0, targetTime))

        if skipSettings.isEnabled && skipSettings.outroSeconds > 0 && duration > skipSettings.outroSeconds + 2.0 {
            bypassOutroForCurrentSeek = clampedTime >= (duration - skipSettings.outroSeconds)
        } else {
            bypassOutroForCurrentSeek = false
        }

        let shouldPlay = forcePlay || isPlaying
        scheduleToken = UUID()
        playerNode.stop()

        seekOffsetFrame = frameForTime(clampedTime)
        currentTime = clampedTime
        needsRescheduleOnPlay = false

        do {
            try ensureAudioSessionAndEngineStarted()
            scheduleSegment(fromFrame: seekOffsetFrame, file: file)
            if shouldPlay {
                playerNode.play()
                isPlaying = true
            } else {
                isPlaying = false
            }
            saveCurrentTrackPosition()
            updateNowPlayingPlaybackState()
        } catch {
            errorMessage = "跳转失败：\(error.localizedDescription)"
            isPlaying = false
        }
    }

    func skipBy(seconds delta: TimeInterval) {
        seek(to: currentTime + delta)
    }

    func nextTrack() {
        guard !queue.isEmpty else { return }
        guard let current = currentIndex else {
            loadTrack(at: 0, autoPlay: true)
            return
        }

        let nextIdx: Int
        switch playMode {
        case .shuffle:
            nextIdx = nextShuffleIndex(from: current)
        case .sequential, .repeatAll, .repeatOne:
            nextIdx = (current + 1) % queue.count
        }
        loadTrack(at: nextIdx, autoPlay: true)
    }

    func previousTrack() {
        guard !queue.isEmpty else { return }
        guard let current = currentIndex else {
            loadTrack(at: 0, autoPlay: true)
            return
        }

        let prevIdx: Int
        switch playMode {
        case .shuffle:
            prevIdx = previousShuffleIndex(from: current)
        case .sequential, .repeatAll, .repeatOne:
            prevIdx = (current - 1 + queue.count) % queue.count
        }
        loadTrack(at: prevIdx, autoPlay: true)
    }

    // MARK: - Natural Track End & Skip Outro

    private func handleTrackDidFinishNaturally() {
        guard !hasHandledCurrentTrackEnd else { return }
        hasHandledCurrentTrackEnd = true

        if let finished = currentTrack {
            PersistenceStore.shared.savePosition(0, for: finished.relativePath)
        }

        // Check episode-based sleep timer
        if case .episodes(let remaining, let total) = sleepTimerTarget {
            let nextRemaining = remaining - 1
            if nextRemaining <= 0 {
                sleepTimerTarget = .off
                sleepTimerRemainingSeconds = 0
                advanceAfterEpisodeSleepTimer()
                return
            } else {
                sleepTimerTarget = .episodes(remaining: nextRemaining, total: total)
            }
        }

        guard let current = currentIndex, !queue.isEmpty else {
            stopCompletely()
            return
        }

        switch playMode {
        case .repeatOne:
            loadTrack(at: current, autoPlay: true, forceFromStart: true)
        case .sequential:
            if current + 1 < queue.count {
                loadTrack(at: current + 1, autoPlay: true, forceFromStart: true)
            } else {
                pauseAtStartOfCurrentOrEnd()
            }
        case .repeatAll:
            let next = (current + 1) % queue.count
            loadTrack(at: next, autoPlay: true, forceFromStart: true)
        case .shuffle:
            let next = nextShuffleIndex(from: current)
            loadTrack(at: next, autoPlay: true, forceFromStart: true)
        }
    }

    private func advanceAfterEpisodeSleepTimer() {
        guard let current = currentIndex, !queue.isEmpty else {
            pause()
            return
        }
        switch playMode {
        case .repeatOne:
            loadTrack(at: current, autoPlay: false, forceFromStart: true)
        case .sequential:
            if current + 1 < queue.count {
                loadTrack(at: current + 1, autoPlay: false, forceFromStart: true)
            } else {
                pauseAtStartOfCurrentOrEnd()
            }
        case .repeatAll:
            let next = (current + 1) % queue.count
            loadTrack(at: next, autoPlay: false, forceFromStart: true)
        case .shuffle:
            let next = nextShuffleIndex(from: current)
            loadTrack(at: next, autoPlay: false, forceFromStart: true)
        }
    }

    private func pauseAtStartOfCurrentOrEnd() {
        scheduleToken = UUID()
        playerNode.stop()
        isPlaying = false
        currentTime = 0
        seekOffsetFrame = 0
        needsRescheduleOnPlay = true
        updateNowPlayingPlaybackState()
    }

    // MARK: - Sleep Timer

    func setSleepTimerMinutes(_ minutes: Int) {
        cancelSleepTimer()
        let secs = max(1, minutes) * 60
        sleepTimerTarget = .minutes(minutes)
        sleepTimerRemainingSeconds = secs
        sleepEndDate = Date().addingTimeInterval(TimeInterval(secs))

        sleepTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tickSleepTimer()
            }
        }
    }

    func setSleepTimerEpisodes(_ episodes: Int) {
        cancelSleepTimer()
        let count = max(1, episodes)
        sleepTimerTarget = .episodes(remaining: count, total: count)
        sleepTimerRemainingSeconds = 0
    }

    func cancelSleepTimer() {
        sleepTimer?.invalidate()
        sleepTimer = nil
        sleepEndDate = nil
        sleepTimerTarget = .off
        sleepTimerRemainingSeconds = 0
    }

    private func tickSleepTimer() {
        guard case .minutes = sleepTimerTarget, let endDate = sleepEndDate else { return }
        let remaining = Int(ceil(endDate.timeIntervalSinceNow))
        if remaining <= 0 {
            cancelSleepTimer()
            if isPlaying {
                pause()
            }
        } else {
            sleepTimerRemainingSeconds = remaining
        }
    }

    // MARK: - EQ

    func applyEQPreset(_ preset: EQPreset) {
        var updated = eqSettings
        updated.preset = preset
        if preset == .original {
            updated.isEnabled = false
            updated.bandGains = preset.defaultGains
        } else {
            updated.isEnabled = true
            if preset != .custom {
                updated.bandGains = preset.defaultGains
            }
        }
        eqSettings = updated
    }

    func setEQBandGain(_ gain: Float, at index: Int) {
        guard index >= 0 && index < 5 else { return }
        var updated = eqSettings
        while updated.bandGains.count < 5 {
            updated.bandGains.append(0)
        }
        updated.isEnabled = true
        updated.preset = .custom
        updated.bandGains[index] = min(12, max(-12, gain))
        eqSettings = updated
    }

    private func applyEQSettings() {
        if !eqSettings.isEnabled || eqSettings.preset == .original {
            eqNode.bypass = true
            for i in 0..<5 {
                eqNode.bands[i].gain = 0
            }
        } else {
            eqNode.bypass = false
            for i in 0..<5 {
                let gain = i < eqSettings.bandGains.count ? eqSettings.bandGains[i] : 0
                eqNode.bands[i].gain = min(12, max(-12, gain))
            }
        }
    }

    // MARK: - Timer & Time Sync

    private func startProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onProgressTick()
            }
        }
    }

    private func onProgressTick() {
        guard isPlaying else { return }
        updateCurrentTimeFromNode()

        // Periodic resume save every 3s
        if Date().timeIntervalSince(lastPositionSaveDate) >= 3.0 {
            saveCurrentTrackPosition()
            lastPositionSaveDate = Date()
        }

        // Skip Outro check
        if !bypassOutroForCurrentSeek,
           skipSettings.isEnabled,
           skipSettings.outroSeconds > 0,
           duration > skipSettings.outroSeconds + 2.0,
           currentTime >= duration - skipSettings.outroSeconds {
            handleTrackDidFinishNaturally()
        }
    }

    private func updateCurrentTimeFromNode() {
        guard isPlaying,
              let nodeTime = playerNode.lastRenderTime,
              nodeTime.isSampleTimeValid,
              let playerTime = playerNode.playerTime(forNodeTime: nodeTime) else {
            return
        }
        let currentFrame = seekOffsetFrame + max(0, playerTime.sampleTime)
        let computed = Double(currentFrame) / sampleRate
        currentTime = min(duration, max(0, computed))
    }

    private func frameForTime(_ time: TimeInterval) -> AVAudioFramePosition {
        let raw = AVAudioFramePosition(time * sampleRate)
        return max(0, min(raw, max(0, totalFrames - 1)))
    }

    private func saveCurrentTrackPosition() {
        guard let track = currentTrack else { return }
        PersistenceStore.shared.savePosition(currentTime, for: track.relativePath)
    }

    // MARK: - Shuffle Helper

    private func rebuildShuffleOrder(keepingCurrent: Bool) {
        var indices = Array(queue.indices)
        indices.shuffle()
        if keepingCurrent, let current = currentIndex, let pos = indices.firstIndex(of: current) {
            indices.remove(at: pos)
            indices.insert(current, at: 0)
        }
        shuffledOrder = indices
    }

    private func nextShuffleIndex(from current: Int) -> Int {
        guard queue.count > 1 else { return current }
        if shuffledOrder.count != queue.count {
            rebuildShuffleOrder(keepingCurrent: true)
        }
        if let pos = shuffledOrder.firstIndex(of: current), pos + 1 < shuffledOrder.count {
            return shuffledOrder[pos + 1]
        }
        rebuildShuffleOrder(keepingCurrent: false)
        if shuffledOrder.first == current, shuffledOrder.count > 1 {
            shuffledOrder.swapAt(0, 1)
        }
        return shuffledOrder.first ?? ((current + 1) % queue.count)
    }

    private func previousShuffleIndex(from current: Int) -> Int {
        guard queue.count > 1 else { return current }
        if let pos = shuffledOrder.firstIndex(of: current), pos > 0 {
            return shuffledOrder[pos - 1]
        }
        return (current - 1 + queue.count) % queue.count
    }

    // MARK: - Metadata & Now Playing Lock Screen

    private func loadMetadataAndArtwork(for track: AudioTrack) {
        artworkTask?.cancel()
        currentArtwork = nil

        let url = track.fileURL
        artworkTask = Task { [weak self] in
            let asset = AVURLAsset(url: url)
            var foundImage: UIImage?
            if let metadata = try? await asset.load(.commonMetadata) {
                for item in metadata where item.commonKey == .commonKeyArtwork {
                    if let data = try? await item.load(.dataValue),
                       let image = UIImage(data: data) {
                        foundImage = image
                        break
                    }
                }
            }
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.currentTrack?.relativePath == track.relativePath else { return }
                self.currentArtwork = foundImage
                self.updateNowPlayingInfo()
            }
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.displayTitle,
            MPMediaItemPropertyAlbumTitle: track.folderDisplayName,
            MPMediaItemPropertyArtist: "韬韬播放器",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(playbackRate)
        ]

        if let artworkImage = currentArtwork ?? defaultLockScreenArtwork {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: artworkImage.size) { _ in
                artworkImage
            }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func updateNowPlayingPlaybackState() {
        guard currentTrack != nil else { return }
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPMediaItemPropertyPlaybackDuration] = duration
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? Double(playbackRate) : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private static func makeFallbackArtwork() -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let colors = [
                UIColor(red: 0.09, green: 0.11, blue: 0.20, alpha: 1.0).cgColor,
                UIColor(red: 0.28, green: 0.24, blue: 0.56, alpha: 1.0).cgColor
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }

            let barColor = UIColor(red: 1.0, green: 0.84, blue: 0.47, alpha: 1.0)
            barColor.setFill()
            let heights: [CGFloat] = [110, 190, 280, 220, 140]
            let barW: CGFloat = 34
            let gap: CGFloat = 24
            let totalW = CGFloat(heights.count) * barW + CGFloat(heights.count - 1) * gap
            let startX = (size.width - totalW) / 2
            for (i, h) in heights.enumerated() {
                let x = startX + CGFloat(i) * (barW + gap)
                let y = (size.height - h) / 2
                let path = UIBezierPath(roundedRect: CGRect(x: x, y: y, width: barW, height: h), cornerRadius: 17)
                path.fill()
            }
        }
    }
}
