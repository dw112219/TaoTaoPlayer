import SwiftUI

struct SleepTimerSheet: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.dismiss) private var dismiss

    private let minuteOptions = [10, 20, 30, 60]
    private let episodeOptions = [1, 2, 3]

    var body: some View {
        let theme = themeManager.theme
        NavigationStack {
            List {
                if player.sleepTimerTarget.isActive {
                    Section {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("定时关闭运行中")
                                    .font(.headline)
                                    .foregroundColor(theme.accent)
                                Text(activeDescription)
                                    .font(.subheadline)
                                    .foregroundColor(theme.textSecondary)
                            }
                            Spacer()
                            Button("取消定时", role: .destructive) {
                                player.cancelSleepTimer()
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(theme.glassFill)
                }

                Section("按时间定时关闭") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(minuteOptions, id: \.self) { mins in
                            let isSelected: Bool = {
                                if case .minutes(let activeMins) = player.sleepTimerTarget {
                                    return activeMins == mins
                                }
                                return false
                            }()
                            Button {
                                player.setSleepTimerMinutes(mins)
                                dismiss()
                            } label: {
                                VStack(spacing: 4) {
                                    Text("\(mins) 分钟")
                                        .font(.headline)
                                    Text("倒计时后暂停")
                                        .font(.caption2)
                                        .opacity(0.75)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(isSelected ? theme.accent : theme.glassFillElevated)
                                .foregroundColor(isSelected ? theme.accentText : theme.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                }
                .listRowBackground(theme.glassFill)

                Section("按集数定时关闭") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
                        ForEach(episodeOptions, id: \.self) { count in
                            let isSelected: Bool = {
                                if case .episodes(_, let total) = player.sleepTimerTarget {
                                    return total == count
                                }
                                return false
                            }()
                            Button {
                                player.setSleepTimerEpisodes(count)
                                dismiss()
                            } label: {
                                VStack(spacing: 4) {
                                    Text("播完 \(count) 集")
                                        .font(.subheadline.weight(.bold))
                                    Text(count == 1 ? "含当前集" : "含当前共\(count)集")
                                        .font(.caption2)
                                        .opacity(0.75)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(isSelected ? theme.accent : theme.glassFillElevated)
                                .foregroundColor(isSelected ? theme.accentText : theme.textPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                }
                .listRowBackground(theme.glassFill)

                if player.sleepTimerTarget.isActive {
                    Section {
                        Button("关闭定时", role: .destructive) {
                            player.cancelSleepTimer()
                            dismiss()
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .listRowBackground(theme.glassFill)
                }
            }
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
            .navigationTitle("定时播放")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var activeDescription: String {
        switch player.sleepTimerTarget {
        case .off:
            return "未开启"
        case .minutes:
            return "剩余 \(TimeFormatter.format(TimeInterval(player.sleepTimerRemainingSeconds))) 后自动停止"
        case .episodes(let remaining, _):
            return "播完当前剩余 \(remaining) 集后自动停止（下次从下一集开始）"
        }
    }
}
