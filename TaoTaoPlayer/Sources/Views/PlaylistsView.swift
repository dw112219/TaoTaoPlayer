import SwiftUI

struct PlaylistsView: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer
    let onPlayStarted: () -> Void

    @State private var showCreateAlert = false
    @State private var newPlaylistName = ""

    var body: some View {
        NavigationStack {
            List {
                Section("当前播放队列") {
                    if player.queue.isEmpty {
                        Text("暂无正在排队播放的音频")
                            .foregroundColor(.secondary)
                    } else {
                        NavigationLink {
                            ActiveQueueDetailView(onPlayStarted: onPlayStarted)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "list.bullet.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(.accentColor)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("正在播放的队列")
                                        .font(.headline)
                                    Text("共 \(player.queue.count) 集 · \(player.playMode.title)")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section {
                    if library.customPlaylists.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("还没有自建播放列表")
                                .font(.subheadline.weight(.medium))
                            Text("点击右上角 + 可创建专属听书列表（例如“睡前听书”、“待听合集”）。")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 6)
                    } else {
                        ForEach(library.customPlaylists) { playlist in
                            NavigationLink {
                                CustomPlaylistDetailView(playlistID: playlist.id, onPlayStarted: onPlayStarted)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "text.badge.star")
                                        .font(.title3)
                                        .foregroundColor(.accentColor)
                                        .frame(width: 30)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(playlist.name)
                                            .font(.headline)
                                        let count = library.resolvedTracks(for: playlist).count
                                        Text("\(count) 集")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .swipeActions(edge: .trailing) {
                                Button("删除", role: .destructive) {
                                    library.deletePlaylist(id: playlist.id)
                                }
                            }
                        }
                    }
                } header: {
                    Text("我的播放列表")
                }
            }
            .navigationTitle("播放列表")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        newPlaylistName = ""
                        showCreateAlert = true
                    } label: {
                        Label("新建列表", systemImage: "plus.circle.fill")
                    }
                }
            }
            .alert("新建播放列表", isPresented: $showCreateAlert) {
                TextField("输入列表名称", text: $newPlaylistName)
                Button("取消", role: .cancel) {}
                Button("创建") {
                    library.createPlaylist(name: newPlaylistName)
                }
            }
        }
    }
}

struct ActiveQueueDetailView: View {
    @EnvironmentObject var player: AudioEnginePlayer
    let onPlayStarted: () -> Void

    var body: some View {
        List {
            Section {
                Picker("播放顺序", selection: $player.playMode) {
                    ForEach(PlayMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.systemImage).tag(mode)
                    }
                }
            }

            Section("队列列表 (\(player.queue.count) 集)") {
                ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                    let isCurrent = player.currentIndex == index
                    Button {
                        player.loadTrack(at: index, autoPlay: true)
                        onPlayStarted()
                    } label: {
                        HStack(spacing: 12) {
                            Text("\(index + 1)")
                                .font(.caption.monospacedDigit())
                                .foregroundColor(isCurrent ? .accentColor : .secondary)
                                .frame(width: 28, alignment: .leading)

                            VStack(alignment: .leading, spacing: 2) {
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
        .navigationTitle("当前播放队列")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                EditButton()
            }
        }
    }
}

struct CustomPlaylistDetailView: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer

    let playlistID: UUID
    let onPlayStarted: () -> Void

    @State private var showAddTracksSheet = false

    private var playlist: CustomPlaylist? {
        library.customPlaylists.first { $0.id == playlistID }
    }

    private var resolvedTracks: [AudioTrack] {
        guard let playlist else { return [] }
        return library.resolvedTracks(for: playlist)
    }

    var body: some View {
        List {
            if !resolvedTracks.isEmpty {
                Section {
                    Button {
                        player.playQueue(resolvedTracks, startingAt: 0)
                        onPlayStarted()
                    } label: {
                        HStack {
                            Image(systemName: "play.fill")
                            Text("播放全部 (\(resolvedTracks.count) 集)")
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(.accentColor)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 4)
                    }
                }
            }

            Section("音频列表") {
                if resolvedTracks.isEmpty {
                    Button {
                        showAddTracksSheet = true
                    } label: {
                        Label("从媒体库添加音频", systemImage: "plus.circle")
                    }
                } else {
                    ForEach(Array(resolvedTracks.enumerated()), id: \.element.id) { idx, track in
                        let isCurrent = player.currentTrack?.relativePath == track.relativePath
                        Button {
                            player.playQueue(resolvedTracks, startingAt: idx)
                            onPlayStarted()
                        } label: {
                            HStack(spacing: 12) {
                                Text("\(idx + 1)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(isCurrent ? .accentColor : .secondary)
                                    .frame(width: 28, alignment: .leading)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(track.displayTitle)
                                        .font(.subheadline.weight(isCurrent ? .bold : .regular))
                                        .foregroundColor(isCurrent ? .accentColor : .primary)
                                        .lineLimit(1)
                                    Text(track.folderDisplayName)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                if track.duration > 0 {
                                    Text(TimeFormatter.format(track.duration))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        library.removeTracks(at: offsets, fromPlaylist: playlistID)
                    }
                    .onMove { source, dest in
                        library.moveTracks(from: source, to: dest, inPlaylist: playlistID)
                    }
                }
            }
        }
        .navigationTitle(playlist?.name ?? "播放列表")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    showAddTracksSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                if !resolvedTracks.isEmpty {
                    EditButton()
                }
            }
        }
        .sheet(isPresented: $showAddTracksSheet) {
            MultiSelectLibraryTracksSheet(playlistID: playlistID)
        }
    }
}

struct MultiSelectLibraryTracksSheet: View {
    @EnvironmentObject var library: LibraryManager
    @Environment(\.dismiss) private var dismiss

    let playlistID: UUID
    @State private var selectedPaths: Set<String> = []
    @State private var searchText = ""

    private var filteredTracks: [AudioTrack] {
        if searchText.isEmpty { return library.allTracks }
        return library.allTracks.filter {
            $0.displayTitle.localizedCaseInsensitiveContains(searchText) ||
            $0.folderDisplayName.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            List(filteredTracks) { track in
                let isSelected = selectedPaths.contains(track.relativePath)
                Button {
                    if isSelected {
                        selectedPaths.remove(track.relativePath)
                    } else {
                        selectedPaths.insert(track.relativePath)
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(isSelected ? .accentColor : .secondary)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.displayTitle)
                                .font(.subheadline)
                                .lineLimit(1)
                            Text(track.folderDisplayName)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("选择音频 (\(selectedPaths.count))")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "搜索音频")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button(selectedPaths.count == filteredTracks.count && !filteredTracks.isEmpty ? "全不选" : "全选") {
                        if selectedPaths.count == filteredTracks.count {
                            selectedPaths.removeAll()
                        } else {
                            selectedPaths = Set(filteredTracks.map(\.relativePath))
                        }
                    }
                    Button("添加") {
                        let chosen = library.allTracks.filter { selectedPaths.contains($0.relativePath) }
                        library.addTracks(chosen, toPlaylist: playlistID)
                        dismiss()
                    }
                    .disabled(selectedPaths.isEmpty)
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
