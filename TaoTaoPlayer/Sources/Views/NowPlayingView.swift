import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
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
        let theme = themeManager.theme
        GeometryReader { geo in
            let horizontalPad: CGFloat = geo.size.width >= 410 ? 24 : 20
            let coverSize = min(max(210, geo.size.width - horizontalPad * 2 - 56), geo.size.height * 0.42, 304)

            Group {
                if let track = player.currentTrack {
                    VStack(spacing: geo.size.height > 720 ? 18 : 14) {
                        topMenuBar(theme: theme)

                        Spacer(minLength: 4)

                        artworkCard(size: coverSize, theme: theme)

                        trackInfoSection(track: track, theme: theme)

                        if let errorMessage = player.errorMessage {
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundColor(theme.accent)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }

                        Spacer(minLength: 2)

                        progressWithSkipRow(theme: theme)

                        mainTransportRow(theme: theme)

                        Spacer(minLength: 4)
                    }
                    .padding(.horizontal, horizontalPad)
                    .padding(.top, 6)
                    .padding(.bottom, 12)
                } else {
                    emptyStateView(theme: theme)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background {
            LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme)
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

    // MARK: - Top Bar (Top-Left Blank, Top-Right Menu Only)

    private func topMenuBar(theme: AppTheme) -> some View {
        HStack {
            Spacer()

            Menu {
                Button {
                    showSpeedSheet = true
                } label: {
                    Label(
                        "播放倍速（\(String(format: "%.1fx", player.playbackRate))）",
                        systemImage: "gauge.with.needle"
                    )
                }

                Button {
                    showSkipSheet = true
                } label: {
                    let skipText = player.skipSettings.isEnabled
                        ? "\(TimeFormatter.formatSeconds(player.skipSettings.introSeconds)) / \(TimeFormatter.formatSeconds(player.skipSettings.outroSeconds))"
                        : "未开启"
                    Label("跳过头尾（\(skipText)）", systemImage: "scissors")
                }

                Button {
                    showEQSheet = true
                } label: {
                    let eqText = (player.eqSettings.isEnabled && player.eqSettings.preset != .original)
                        ? player.eqSettings.preset.rawValue
                        : "原声直出"
                    Label("均衡器（\(eqText)）", systemImage: "slider.vertical.3")
                }

                Divider()

                Button {
                    showSleepSheet = true
                } label: {
                    Label(sleepMenuTitle, systemImage: "alarm")
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 36, height: 36)
                    Circle()
                        .fill(theme.glassFill)
                        .frame(width: 36, height: 36)
                    Circle()
                        .stroke(theme.glassStroke, lineWidth: 1)
                        .frame(width: 36, height: 36)
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(theme.textPrimary)
                }
                .contentShape(Circle())
            }
        }
    }

    // MARK: - Cover Artwork (No audio format displayed)

    private func artworkCard(size: CGFloat, theme: AppTheme) -> some View {
        Group {
            if let image = player.currentArtwork {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image("BookCover")
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(theme.glassStroke, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(theme.isDark ? 0.48 : 0.18), radius: 26, y: 14)
        .scaleEffect(player.isPlaying ? 1.0 : 0.93)
        .animation(.spring(response: 0.38, dampingFraction: 0.78), value: player.isPlaying)
    }

    private func trackInfoSection(track: AudioTrack, theme: AppTheme) -> some View {
        Text(track.displayTitle)
            .font(.title3.weight(.bold))
            .foregroundColor(theme.textPrimary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .truncationMode(.tail)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }

    // MARK: - Reference Layout Row 1: [↺]  [Slider + Times]  [↻]

    private func progressWithSkipRow(theme: AppTheme) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Button {
                player.skipBy(seconds: -15)
            } label: {
                Image(systemName: "gobackward")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundColor(theme.textPrimary.opacity(0.20))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)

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
                .tint(theme.accent)

                HStack {
                    Text(TimeFormatter.format(displayedTime))
                    Spacer()
                    Text(TimeFormatter.format(player.duration))
                }
                .font(.caption.monospacedDigit())
                .foregroundColor(theme.textSecondary)
            }

            Button {
                player.skipBy(seconds: 15)
            } label: {
                Image(systemName: "goforward")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundColor(theme.textPrimary.opacity(0.20))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Reference Layout Row 2: [Queue]  [Prev]  [Play/Pause]  [Next]  [Sleep Timer]

    private func mainTransportRow(theme: AppTheme) -> some View {
        HStack(spacing: 0) {
            Button {
                showQueueSheet = true
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 23, weight: .medium))
                    .foregroundColor(theme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.plain)

            Button {
                player.previousTrack()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 25))
                    .foregroundColor(theme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.plain)

            Button {
                player.togglePlayPause()
            } label: {
                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 68, height: 68)
                    Circle()
                        .fill(theme.glassFill)
                        .frame(width: 68, height: 68)
                    Circle()
                        .stroke(theme.glassStroke.opacity(0.65), lineWidth: 0.8)
                        .frame(width: 68, height: 68)
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 27, weight: .medium))
                        .foregroundColor(theme.textPrimary)
                        .offset(x: player.isPlaying ? 0 : 1.5)
                }
                .shadow(color: Color.black.opacity(theme.isDark ? 0.24 : 0.10), radius: 12, y: 5)
            }
            .padding(.horizontal, 8)
            .buttonStyle(.plain)

            Button {
                player.nextTrack()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 25))
                    .foregroundColor(theme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.plain)

            Button {
                showSleepSheet = true
            } label: {
                VStack(spacing: 2) {
                    Image(systemName: "alarm")
                        .font(.system(size: 23, weight: .regular))
                    if let badge = sleepShortBadge {
                        Text(badge)
                            .font(.system(size: 9, weight: .semibold).monospacedDigit())
                    }
                }
                .foregroundColor(player.sleepTimerTarget.isActive ? theme.accent : theme.textPrimary.opacity(0.45))
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 4)
    }

    private func emptyStateView(theme: AppTheme) -> some View {
        VStack(spacing: 20) {
            Spacer()

            Image("BookCover")
                .resizable()
                .scaledToFill()
                .frame(width: 170, height: 170)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(theme.glassStroke, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.35), radius: 18, y: 10)

            Text("Tao Player")
                .font(.title.bold())
                .foregroundColor(theme.textPrimary)

            Text("还没有正在播放的音频\n请前往「媒体库」导入本地音频或通过 Wi-Fi 传书")
                .font(.subheadline)
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            Button {
                onGoToLibrary()
            } label: {
                Label("前往媒体库导入", systemImage: "folder.badge.plus")
                    .font(.headline)
                    .foregroundColor(theme.accentText)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(theme.accent)
                    .clipShape(Capsule())
            }
            .padding(.top, 6)

            Spacer()
        }
        .padding(24)
    }

    private var sleepMenuTitle: String {
        switch player.sleepTimerTarget {
        case .off:
            return "定时播放（未开启）"
        case .minutes:
            return "定时播放（剩 \(TimeFormatter.format(TimeInterval(player.sleepTimerRemainingSeconds)))）"
        case .episodes(let remaining, _):
            return "定时播放（剩 \(remaining) 集）"
        }
    }

    private var sleepShortBadge: String? {
        switch player.sleepTimerTarget {
        case .off:
            return nil
        case .minutes:
            return TimeFormatter.format(TimeInterval(player.sleepTimerRemainingSeconds))
        case .episodes(let remaining, _):
            return "\(remaining)集"
        }
    }
}
