import SwiftUI

struct PlaylistsView: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    let onPlayStarted: () -> Void

    @State private var showCreateAlert = false
    @State private var newPlaylistName = ""

    var body: some View {
        let theme = themeManager.theme
        NavigationStack {
            List {
                Section("当前播放队列") {
                    if player.queue.isEmpty {
                        Text("暂无正在排队播放的音频")
                            .foregroundColor(theme.textSecondary)
                            .listRowBackground(theme.glassFill)
                    } else {
                        NavigationLink {
                            ActiveQueueDetailView(onPlayStarted: onPlayStarted)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "list.bullet.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(theme.accent)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("正在播放的队列")
                                        .font(.headline)
                                        .foregroundColor(theme.textPrimary)
                                    let epLabel = player.currentIndex.map { "第 \($0 + 1) 集 · " } ?? ""
                                    Text("\(epLabel)共 \(player.queue.count) 集 · \(player.playMode.title)")
                                        .font(.caption)
                                        .foregroundColor(theme.textSecondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowBackground(theme.glassFill)
                    }
                }

                Section {
                    if library.customPlaylists.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("还没有自建播放列表")
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(theme.textPrimary)
                            Text("点击右上角 + 可创建专属听书列表（例如“睡前听书”、“待听合集”）。")
                                .font(.caption)
                                .foregroundColor(theme.textSecondary)
                        }
                        .padding(.vertical, 6)
                        .listRowBackground(theme.glassFill)
                    } else {
                        ForEach(library.customPlaylists) { playlist in
                            NavigationLink {
                                CustomPlaylistDetailView(playlistID: playlist.id, onPlayStarted: onPlayStarted)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "text.badge.star")
                                        .font(.title3)
                                        .foregroundColor(theme.accent)
                                        .frame(width: 30)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(playlist.name)
                                            .font(.headline)
                                            .foregroundColor(theme.textPrimary)
                                        let count = library.resolvedTracks(for: playlist).count
                                        Text("\(count) 集")
                                            .font(.caption)
                                            .foregroundColor(theme.textSecondary)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .listRowBackground(theme.glassFill)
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
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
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
    @EnvironmentObject var themeManager: ThemeManager
    let onPlayStarted: () -> Void

    var body: some View {
        let theme = themeManager.theme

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

                if let activeIdx = player.currentIndex, player.queue.indices.contains(activeIdx) {
                    Section {
                        CurrentTrackJumpBanner(activeIndex: activeIdx, theme: theme) {
                            jumpToCurrent(proxy: proxy)
                        }
                        .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    }
                    .listRowBackground(Color.clear)
                }

                Section("队列列表（共 \(player.queue.count) 集）") {
                    ForEach(Array(player.queue.indices), id: \.self) { index in
                        let track = player.queue[index]
                        let isCurrent = player.currentIndex == index
                        Button {
                            player.loadTrack(at: index, autoPlay: true)
                            onPlayStarted()
                        } label: {
                            HStack(spacing: 12) {
                                Text("\(index + 1)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(isCurrent ? theme.accent : theme.textSecondary)
                                    .frame(width: 36, alignment: .leading)

                                VStack(alignment: .leading, spacing: 2) {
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
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
            .onAppear {
                jumpToCurrent(proxy: proxy)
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

struct CustomPlaylistDetailView: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager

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

    private var currentPlayingIndexInList: Int? {
        guard let curPath = player.currentTrack?.relativePath else { return nil }
        return resolvedTracks.firstIndex { $0.relativePath == curPath }
    }

    var body: some View {
        let theme = themeManager.theme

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

                if !resolvedTracks.isEmpty {
                    Section {
                        Button {
                            let startIdx = player.playMode == .reverse ? resolvedTracks.count - 1 : 0
                            player.playQueue(resolvedTracks, startingAt: startIdx)
                            onPlayStarted()
                        } label: {
                            HStack {
                                Image(systemName: "play.fill")
                                Text("\(player.playMode.title)全部 (\(resolvedTracks.count) 集)")
                                    .fontWeight(.semibold)
                            }
                            .foregroundColor(theme.accent)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 4)
                        }
                    }
                    .listRowBackground(theme.glassFill)

                    if let activeIdx = currentPlayingIndexInList {
                        Section {
                            CurrentTrackJumpBanner(activeIndex: activeIdx, theme: theme) {
                                jumpToCurrent(proxy: proxy)
                            }
                            .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                        }
                        .listRowBackground(Color.clear)
                    }
                }

                Section(resolvedTracks.isEmpty ? "音频列表" : "音频列表（共 \(resolvedTracks.count) 集）") {
                    if resolvedTracks.isEmpty {
                        Button {
                            showAddTracksSheet = true
                        } label: {
                            Label("从媒体库添加音频", systemImage: "plus.circle")
                        }
                        .listRowBackground(theme.glassFill)
                    } else {
                        ForEach(Array(resolvedTracks.indices), id: \.self) { idx in
                            let track = resolvedTracks[idx]
                            let isCurrent = player.currentTrack?.relativePath == track.relativePath
                            Button {
                                player.playQueue(resolvedTracks, startingAt: idx)
                                onPlayStarted()
                            } label: {
                                HStack(spacing: 12) {
                                    Text("\(idx + 1)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(isCurrent ? theme.accent : theme.textSecondary)
                                        .frame(width: 36, alignment: .leading)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(track.displayTitle)
                                            .font(.subheadline.weight(isCurrent ? .bold : .regular))
                                            .foregroundColor(isCurrent ? theme.accent : theme.textPrimary)
                                            .lineLimit(1)
                                        Text(track.folderDisplayName)
                                            .font(.caption2)
                                            .foregroundColor(theme.textSecondary)
                                    }
                                    Spacer()
                                    if track.duration > 0 {
                                        Text(TimeFormatter.format(track.duration))
                                            .font(.caption2.monospacedDigit())
                                            .foregroundColor(theme.textSecondary)
                                    }
                                }
                            }
                            .id(track.id)
                            .buttonStyle(.plain)
                            .listRowBackground(isCurrent ? theme.accent.opacity(0.14) : theme.glassFill)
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
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
            .onAppear {
                jumpToCurrent(proxy: proxy)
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

    private func jumpToCurrent(proxy: ScrollViewProxy) {
        guard let cur = currentPlayingIndexInList, resolvedTracks.indices.contains(cur) else { return }
        let targetID = resolvedTracks[cur].id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation {
                proxy.scrollTo(targetID, anchor: .center)
            }
        }
    }
}

struct MultiSelectLibraryTracksSheet: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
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
        let theme = themeManager.theme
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
                            .foregroundColor(isSelected ? theme.accent : theme.textSecondary)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.displayTitle)
                                .font(.subheadline)
                                .foregroundColor(theme.textPrimary)
                                .lineLimit(1)
                            Text(track.folderDisplayName)
                                .font(.caption2)
                                .foregroundColor(theme.textSecondary)
                        }
                    }
                }
                .buttonStyle(.plain)
                .listRowBackground(theme.glassFill)
            }
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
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
