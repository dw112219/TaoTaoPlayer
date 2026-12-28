import SwiftUI

@main
struct TaoTaoPlayerApp: App {
    @StateObject private var player = AudioEnginePlayer()
    @StateObject private var library = LibraryManager()
    @StateObject private var themeManager = ThemeManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
                .environmentObject(library)
                .environmentObject(themeManager)
                .onAppear {
                    player.restoreLastSession(from: library.allTracks)
                }
                .onChange(of: library.allTracks) { newTracks in
                    player.syncAvailableTracks(newTracks)
                    if player.queue.isEmpty && !newTracks.isEmpty {
                        player.restoreLastSession(from: newTracks)
                    }
                }
                .onOpenURL { url in
                    library.handleIncomingExternalURL(url)
                }
        }
    }
}
