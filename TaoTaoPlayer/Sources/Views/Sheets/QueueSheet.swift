import SwiftUI

struct QueueSheet: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if player.queue.isEmpty {
                    Text("当前播放队列为空")
                        .foregroundColor(.secondary)
                } else {
                    Section {
                        Picker("播放顺序", selection: $player.playMode) {
                            ForEach(PlayMode.allCases) { mode in
                                Label(mode.title, systemImage: mode.systemImage).tag(mode)
                            }
                        }
                    }

                    Section("当前队列 (\(player.queue.count) 集)") {
                        ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                            let isCurrent = player.currentIndex == index
                            Button {
                                player.loadTrack(at: index, autoPlay: true)
                            } label: {
                                HStack(spacing: 12) {
                                    Text("\(index + 1)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(isCurrent ? .accentColor : .secondary)
                                        .frame(width: 28, alignment: .leading)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(track.displayTitle)
                                            .font(.subheadline.weight(isCurrent ? .bold : .regular))
                                            .foregroundColor(isCurrent ? .accentColor : .primary)
                                            .lineLimit(1)
                                        Text(track.folderDisplayName)
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }

                                    Spacer()

                                    if isCurrent {
                                        Image(systemName: player.isPlaying ? "waveform" : "pause.fill")
                                            .foregroundColor(.accentColor)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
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
}
