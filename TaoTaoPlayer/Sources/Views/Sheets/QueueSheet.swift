import SwiftUI

struct QueueSheet: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let theme = themeManager.theme

        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    Section("播放顺序") {
                        Picker("播放顺序", selection: $player.playMode) {
                            ForEach(PlayMode.allCases) { mode in
                                Label(mode.title, systemImage: mode.systemImage).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .listRowBackground(theme.glassFill)

                    if player.queue.isEmpty {
                        Text("当前播放队列为空")
                            .foregroundColor(theme.textSecondary)
                            .listRowBackground(theme.glassFill)
                    } else {
                        if let activeIdx = player.currentIndex, player.queue.indices.contains(activeIdx) {
                            Section {
                                CurrentTrackJumpBanner(activeIndex: activeIdx, theme: theme) {
                                    jumpToCurrent(proxy: proxy)
                                }
                                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                            }
                            .listRowBackground(Color.clear)
                        }

                        Section("播放列表（共 \(player.queue.count) 集）") {
                            ForEach(Array(player.queue.indices), id: \.self) { index in
                                let track = player.queue[index]
                                let isCurrent = player.currentIndex == index
                                Button {
                                    player.loadTrack(at: index, autoPlay: true)
                                    jumpToCurrent(proxy: proxy)
                                } label: {
                                    HStack(spacing: 12) {
                                        Text("\(index + 1)")
                                            .font(.caption.monospacedDigit())
                                            .foregroundColor(isCurrent ? theme.accent : theme.textSecondary)
                                            .frame(width: 36, alignment: .leading)

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(track.displayTitle)
                                                .font(.subheadline.weight(isCurrent ? .bold : .regular))
                                                .foregroundColor(isCurrent ? theme.accent : theme.textPrimary)
                                                .lineLimit(1)
                                            Text(track.folderDisplayName)
                                                .font(.caption2)
                                                .foregroundColor(theme.textSecondary)
                                        }

                                        Spacer()

                                        if isCurrent {
                                            Image(systemName: player.isPlaying ? "waveform" : "pause.fill")
                                                .foregroundColor(theme.accent)
                                        }
                                    }
                                }
                                .id(track.id)
                                .buttonStyle(.plain)
                                .listRowBackground(isCurrent ? theme.accent.opacity(0.14) : theme.glassFill)
                            }
                            .onDelete { offsets in
                                player.removeFromQueue(at: offsets)
                            }
                            .onMove { source, dest in
                                player.moveInQueue(from: source, to: dest)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
                .onAppear {
                    jumpToCurrent(proxy: proxy)
                }
            }
            .navigationTitle("播放队列")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !player.queue.isEmpty {
                        EditButton()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func jumpToCurrent(proxy: ScrollViewProxy) {
        guard let cur = player.currentIndex, player.queue.indices.contains(cur) else { return }
        let targetID = player.queue[cur].id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation {
                proxy.scrollTo(targetID, anchor: .center)
            }
        }
    }
}
