import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject var player: AudioEnginePlayer
    let onGoToLibrary: () -> Void

    @State private var isDraggingSlider = false
    @State private var sliderPosition: TimeInterval = 0

    @State private var showSpeedSheet = false
    @State private var showSleepSheet = false
    @State private var showSkipSheet = false
    @State private var showEQSheet = false
    @State private var showQueueSheet = false

    private var displayedTime: TimeInterval {
        isDraggingSlider ? sliderPosition : player.currentTime
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.07, green: 0.09, blue: 0.17),
                    Color(red: 0.12, green: 0.15, blue: 0.28),
                    Color(red: 0.06, green: 0.08, blue: 0.14)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            if let track = player.currentTrack {
                VStack(spacing: 18) {
                    headerStatusRow(track: track)

                    Spacer(minLength: 4)

                    artworkCard(track: track)

                    trackInfoSection(track: track)

                    if let errorMessage = player.errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    progressSection

                    transportControls

                    featureDock

                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
            } else {
                emptyStateView
            }
        }
        .sheet(isPresented: $showSpeedSheet) {
            SpeedControlSheet()
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showSleepSheet) {
            SleepTimerSheet()
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showSkipSheet) {
            SkipIntroOutroSheet()
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showEQSheet) {
            EqualizerSheet()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showQueueSheet) {
            QueueSheet()
                .presentationDetents([.medium, .large])
        }
    }

    // MARK: - Subviews

    private func headerStatusRow(track: AudioTrack) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(track.folderDisplayName)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.75))
                    .lineLimit(1)
                if let idx = player.currentIndex {
                    Text("第 \(idx + 1) / \(player.queue.count) 集")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.5))
                }
            }

            Spacer()

            HStack(spacing: 6) {
                if player.skipSettings.isEnabled && (player.skipSettings.introSeconds > 0 || player.skipSettings.outroSeconds > 0) {
                    statusPill(
                        text: "跳过 \(Int(player.skipSettings.introSeconds))s/\(Int(player.skipSettings.outroSeconds))s",
                        color: .cyan
                    )
                }
                switch player.sleepTimerTarget {
                case .off:
                    EmptyView()
                case .minutes:
                    statusPill(
                        text: "定时 \(TimeFormatter.format(TimeInterval(player.sleepTimerRemainingSeconds)))",
                        color: Color(red: 1.0, green: 0.78, blue: 0.35)
                    )
                case .episodes(let remaining, _):
                    statusPill(
                        text: "剩 \(remaining) 集停",
                        color: Color(red: 1.0, green: 0.78, blue: 0.35)
                    )
                }
            }
        }
    }

    private func statusPill(text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundColor(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.16))
            .clipShape(Capsule())
    }

    private func artworkCard(track: AudioTrack) -> some View {
        ZStack {
            if let image = player.currentArtwork {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.16, green: 0.20, blue: 0.38),
                            Color(red: 0.33, green: 0.25, blue: 0.54)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    VStack(spacing: 14) {
                        Image(systemName: player.isPlaying ? "waveform" : "headphones")
                            .font(.system(size: 56, weight: .medium))
                            .foregroundColor(Color(red: 1.0, green: 0.84, blue: 0.47))

                        Text(track.folderDisplayName)
                            .font(.headline)
                            .foregroundColor(.white.opacity(0.92))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                            .lineLimit(2)

                        Text("\(track.fileExtension) · \(player.eqSettings.isEnabled && player.eqSettings.preset != .original ? player.eqSettings.preset.rawValue : "原始最高音质")")
                            .font(.caption2.weight(.medium))
                            .foregroundColor(.white.opacity(0.65))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.24))
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .frame(maxWidth: 270, maxHeight: 270)
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.45), radius: 22, y: 12)
        .scaleEffect(player.isPlaying ? 1.0 : 0.94)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: player.isPlaying)
    }

    private func trackInfoSection(track: AudioTrack) -> some View {
        VStack(spacing: 6) {
            Text(track.displayTitle)
                .font(.title3.weight(.bold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            Text(track.fileName)
                .font(.caption)
                .foregroundColor(.white.opacity(0.5))
                .lineLimit(1)
        }
    }

    private var progressSection: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { displayedTime },
                    set: { sliderPosition = $0 }
                ),
                in: 0...max(1, player.duration),
                onEditingChanged: { editing in
                    if editing {
                        sliderPosition = player.currentTime
                        isDraggingSlider = true
                    } else {
                        isDraggingSlider = false
                        player.seek(to: sliderPosition)
                    }
                }
            )
            .tint(Color(red: 1.0, green: 0.78, blue: 0.35))

            HStack {
                Text(TimeFormatter.format(displayedTime))
                Spacer()
                let remaining = max(0, player.duration - displayedTime)
                Text("-\(TimeFormatter.format(remaining))")
            }
            .font(.caption.monospacedDigit())
            .foregroundColor(.white.opacity(0.68))
        }
    }

    private var transportControls: some View {
        HStack(spacing: 0) {
            Button {
                player.playMode = player.playMode.next
            } label: {
                VStack(spacing: 2) {
                    Image(systemName: player.playMode.systemImage)
                        .font(.body)
                    Text(shortPlayModeLabel)
                        .font(.system(size: 10))
                }
                .foregroundColor(.white.opacity(0.85))
                .frame(maxWidth: .infinity)
            }

            Button {
                player.skipBy(seconds: -15)
            } label: {
                Image(systemName: "gobackward.15")
                    .font(.title3)
                    .foregroundColor(.white.opacity(0.9))
                    .frame(maxWidth: .infinity)
            }

            Button {
                player.previousTrack()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
            }

            Button {
                player.togglePlayPause()
            } label: {
                ZStack {
                    Circle()
                        .fill(Color(red: 1.0, green: 0.78, blue: 0.35))
                        .frame(width: 68, height: 68)
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title)
                        .foregroundColor(Color(red: 0.1, green: 0.1, blue: 0.15))
                        .offset(x: player.isPlaying ? 0 : 2)
                }
            }
            .padding(.horizontal, 6)

            Button {
                player.nextTrack()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
            }

            Button {
                player.skipBy(seconds: 30)
            } label: {
                Image(systemName: "goforward.30")
                    .font(.title3)
                    .foregroundColor(.white.opacity(0.9))
                    .frame(maxWidth: .infinity)
            }

            Button {
                showQueueSheet = true
            } label: {
                VStack(spacing: 2) {
                    Image(systemName: "list.bullet")
                        .font(.body)
                    Text("队列")
                        .font(.system(size: 10))
                }
                .foregroundColor(.white.opacity(0.85))
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var featureDock: some View {
        HStack(spacing: 10) {
            dockButton(
                icon: "gauge.with.needle",
                title: String(format: "%.2gx", player.playbackRate),
                isActive: abs(player.playbackRate - 1.0) > 0.01
            ) {
                showSpeedSheet = true
            }

            dockButton(
                icon: "moon.zzz.fill",
                title: sleepButtonTitle,
                isActive: player.sleepTimerTarget.isActive
            ) {
                showSleepSheet = true
            }

            dockButton(
                icon: "scissors",
                title: "跳过头尾",
                isActive: player.skipSettings.isEnabled && (player.skipSettings.introSeconds > 0 || player.skipSettings.outroSeconds > 0)
            ) {
                showSkipSheet = true
            }

            dockButton(
                icon: "slider.vertical.3",
                title: player.eqSettings.isEnabled && player.eqSettings.preset != .original ? player.eqSettings.preset.rawValue : "均衡器",
                isActive: player.eqSettings.isEnabled && player.eqSettings.preset != .original
            ) {
                showEQSheet = true
            }
        }
    }

    private func dockButton(icon: String, title: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                Text(title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundColor(isActive ? Color(red: 1.0, green: 0.82, blue: 0.42) : .white.opacity(0.82))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(isActive ? Color(red: 1.0, green: 0.78, blue: 0.35).opacity(0.16) : Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "headphones.circle.fill")
                .font(.system(size: 76))
                .foregroundColor(Color(red: 1.0, green: 0.82, blue: 0.42))

            Text("韬韬播放器")
                .font(.title.bold())
                .foregroundColor(.white)

            Text("还没有正在播放的音频\n请前往「媒体库」导入本地音频或通过 Wi-Fi 传书")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            Button {
                onGoToLibrary()
            } label: {
                Label("前往媒体库导入", systemImage: "folder.badge.plus")
                    .font(.headline)
                    .foregroundColor(Color(red: 0.1, green: 0.1, blue: 0.15))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color(red: 1.0, green: 0.78, blue: 0.35))
                    .clipShape(Capsule())
            }
            .padding(.top, 6)
        }
        .padding(32)
    }

    private var shortPlayModeLabel: String {
        switch player.playMode {
        case .sequential: return "顺序"
        case .repeatAll: return "循环"
        case .repeatOne: return "单曲"
        case .shuffle: return "随机"
        }
    }

    private var sleepButtonTitle: String {
        switch player.sleepTimerTarget {
        case .off:
            return "定时"
        case .minutes:
            return TimeFormatter.format(TimeInterval(player.sleepTimerRemainingSeconds))
        case .episodes(let remaining, _):
            return "剩\(remaining)集"
        }
    }
}
