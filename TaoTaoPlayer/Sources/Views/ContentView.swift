import SwiftUI

struct ContentView: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var library: LibraryManager
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            NowPlayingView(onGoToLibrary: { selectedTab = 1 })
                .tabItem {
                    Label("播放", systemImage: "play.circle.fill")
                }
                .tag(0)

            LibraryView(onPlayStarted: { selectedTab = 0 })
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if player.currentTrack != nil {
                        MiniPlayerBar {
                            selectedTab = 0
                        }
                    }
                }
                .tabItem {
                    Label("媒体库", systemImage: "books.vertical.fill")
                }
                .tag(1)

            PlaylistsView(onPlayStarted: { selectedTab = 0 })
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if player.currentTrack != nil {
                        MiniPlayerBar {
                            selectedTab = 0
                        }
                    }
                }
                .tabItem {
                    Label("播放列表", systemImage: "list.bullet.rectangle.portrait")
                }
                .tag(2)
        }
        .preferredColorScheme(.dark)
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
}
