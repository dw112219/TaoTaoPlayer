import SwiftUI

struct ContentView: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var themeManager: ThemeManager
    @State private var selectedTab: Int = 0

    var body: some View {
        let theme = themeManager.theme
        TabView(selection: $selectedTab) {
            Group {
                NowPlayingView(onGoToLibrary: { selectedTab = 1 })
                    .tag(0)

                LibraryView(onPlayStarted: { selectedTab = 0 })
                    .tag(1)

                PlaylistsView(onPlayStarted: { selectedTab = 0 })
                    .tag(2)
            }
            .toolbar(.hidden, for: .tabBar)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                if selectedTab != 0 && player.currentTrack != nil {
                    MiniPlayerBar {
                        selectedTab = 0
                    }
                }

                liquidGlassTabBar(theme: theme)
            }
            .padding(.bottom, 4)
        }
        .tint(theme.accent)
        .preferredColorScheme(theme.isDark ? .dark : .light)
        .alert("提示", isPresented: Binding(
            get: { library.alertMessage != nil },
            set: { if !$0 { library.alertMessage = nil } }
        )) {
            Button("确定", role: .cancel) {
                library.alertMessage = nil
            }
        } message: {
            Text(library.alertMessage ?? "")
        }
    }

    private func liquidGlassTabBar(theme: AppTheme) -> some View {
        HStack(spacing: 4) {
            tabBarItem(index: 0, title: "播放", systemImage: "play.circle.fill", theme: theme)
            tabBarItem(index: 1, title: "媒体库", systemImage: "books.vertical.fill", theme: theme)
            tabBarItem(index: 2, title: "播放列表", systemImage: "list.bullet.rectangle.portrait", theme: theme)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .liquidGlass(theme: theme, cornerRadius: 28, elevated: true)
        .padding(.horizontal, 18)
    }

    private func tabBarItem(index: Int, title: String, systemImage: String, theme: AppTheme) -> some View {
        let isSelected = selectedTab == index
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedTab = index
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundColor(isSelected ? theme.accent : theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                Group {
                    if isSelected {
                        Capsule()
                            .fill(theme.accent.opacity(theme.isDark ? 0.16 : 0.12))
                    }
                }
            )
        }
        .buttonStyle(.plain)
    }
}
