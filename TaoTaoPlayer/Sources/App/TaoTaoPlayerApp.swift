import SwiftUI

@main
struct TaoTaoPlayerApp: App {
    @StateObject private var player = AudioEnginePlayer()
    @StateObject private var library = LibraryManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
                .environmentObject(library)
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
