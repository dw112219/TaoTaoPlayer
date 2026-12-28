import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    let onPlayStarted: () -> Void

    @State private var showAudioFileImporter = false
    @State private var showFolderImporter = false
    @State private var importTargetFolder: String? = nil
    @State private var showWiFiSheet = false
    @State private var showNewFolderAlert = false
    @State private var showThemeSheet = false
    @State private var newFolderName = ""
    @State private var searchText = ""

    var body: some View {
        let theme = themeManager.theme
        NavigationStack {
            List {
                if library.isImporting {
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text(library.importStatusMessage ?? "正在导入音频...")
                                .font(.subheadline)
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(theme.glassFill)
                }

                if library.allTracks.isEmpty && library.folders.isEmpty {
                    Section {
                        emptyLibraryCard(theme: theme)
                    }
                    .listRowBackground(Color.clear)
                } else {
                    if !searchText.isEmpty {
                        Section("搜索结果 (\(filteredAllTracks.count))") {
                            ForEach(filteredAllTracks) { track in
                                TrackRowView(
                                    track: track,
                                    isCurrent: player.currentTrack?.relativePath == track.relativePath,
                                    isPlaying: player.isPlaying,
                                    savedPosition: PersistenceStore.shared.savedPosition(for: track.relativePath),
                                    theme: theme,
                                    onPlay: {
                                        if let idx = filteredAllTracks.firstIndex(of: track) {
                                            player.playQueue(filteredAllTracks, startingAt: idx)
                                            onPlayStarted()
                                        }
                                    },
                                    onDelete: {
                                        library.deleteTrack(track)
                                    }
                                )
                                .listRowBackground(theme.glassFill)
                            }
                        }
                    } else {
                        Section {
                            NavigationLink {
                                TrackCollectionView(
                                    title: "全部音频",
                                    folderNameForImport: nil,
                                    tracks: library.allTracks,
                                    onPlayStarted: onPlayStarted,
                                    onImportFiles: {
                                        importTargetFolder = nil
                                        showAudioFileImporter = true
                                    },
                                    onImportFolder: {
                                        importTargetFolder = nil
                                        showFolderImporter = true
                                    }
                                )
                            } label: {
                                HStack(spacing: 14) {
                                    Image("BookCover")
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 44, height: 44)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("全部音频")
                                            .font(.headline)
                                            .foregroundColor(theme.textPrimary)
                                        Text("共 \(library.allTracks.count) 个文件")
                                            .font(.caption)
                                            .foregroundColor(theme.textSecondary)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .listRowBackground(theme.glassFill)
                        }

                        Section("书籍 / 文件夹") {
                            ForEach(library.folders) { folder in
                                NavigationLink {
                                    TrackCollectionView(
                                        title: folder.displayName,
                                        folderNameForImport: folder.name.isEmpty ? nil : folder.name,
                                        tracks: folder.tracks,
                                        onPlayStarted: onPlayStarted,
                                        onImportFiles: {
                                            importTargetFolder = folder.name.isEmpty ? nil : folder.name
                                            showAudioFileImporter = true
                                        },
                                        onImportFolder: {
                                            importTargetFolder = folder.name.isEmpty ? nil : folder.name
                                            showFolderImporter = true
                                        }
                                    )
                                } label: {
                                    HStack(spacing: 14) {
                                        Image("BookCover")
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 44, height: 44)
                                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(folder.displayName)
                                                .font(.headline)
                                                .foregroundColor(theme.textPrimary)
                                                .lineLimit(1)
                                            Text("\(folder.tracks.count) 集")
                                                .font(.caption)
                                                .foregroundColor(theme.textSecondary)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                                .listRowBackground(theme.glassFill)
                                .swipeActions(edge: .trailing) {
                                    if !folder.name.isEmpty {
                                        Button("删除", role: .destructive) {
                                            library.deleteFolder(folder.name)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
            .navigationTitle("媒体库")
            .searchable(text: $searchText, prompt: "搜索集数或文件名")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showWiFiSheet = true
                    } label: {
                        Label("Wi-Fi 传书", systemImage: "wifi")
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            importTargetFolder = nil
                            showAudioFileImporter = true
                        } label: {
                            Label("从「文件」选择音频", systemImage: "doc.badge.plus")
                        }

                        Button {
                            importTargetFolder = nil
                            showFolderImporter = true
                        } label: {
                            Label("从「文件」选择整个文件夹", systemImage: "folder.badge.plus")
                        }

                        Button {
                            showWiFiSheet = true
                        } label: {
                            Label("Wi-Fi 无线传书", systemImage: "wifi")
                        }

                        Divider()

                        Button {
                            newFolderName = ""
                            showNewFolderAlert = true
                        } label: {
                            Label("新建文件夹", systemImage: "folder.fill.badge.plus")
                        }

                        Button {
                            showThemeSheet = true
                        } label: {
                            Label("界面色调（液态玻璃）", systemImage: "paintpalette")
                        }

                        Button {
                            library.reloadLibrary()
                        } label: {
                            Label("刷新本地目录", systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .background {
                Color.clear
                    .fileImporter(
                        isPresented: $showAudioFileImporter,
                        allowedContentTypes: [.audio],
                        allowsMultipleSelection: true
                    ) { result in
                        if case .success(let urls) = result {
                            library.importURLs(urls, targetFolder: importTargetFolder)
                        }
                    }
            }
            .background {
                Color.clear
                    .fileImporter(
                        isPresented: $showFolderImporter,
                        allowedContentTypes: [.folder],
                        allowsMultipleSelection: true
                    ) { result in
                        if case .success(let urls) = result {
                            library.importURLs(urls, targetFolder: importTargetFolder)
                        }
                    }
            }
            .sheet(isPresented: $showWiFiSheet) {
                WiFiTransferSheet()
            }
            .sheet(isPresented: $showThemeSheet) {
                ThemePickerSheet()
                    .presentationDetents([.medium])
            }
            .alert("新建文件夹", isPresented: $showNewFolderAlert) {
                TextField("输入书名或文件夹名称", text: $newFolderName)
                Button("取消", role: .cancel) {}
                Button("创建") {
                    library.createFolder(name: newFolderName)
                }
            }
        }
    }

    private var filteredAllTracks: [AudioTrack] {
        library.allTracks.filter {
            $0.displayTitle.localizedCaseInsensitiveContains(searchText) ||
            $0.folderDisplayName.localizedCaseInsensitiveContains(searchText)
        }
    }

    private func emptyLibraryCard(theme: AppTheme) -> some View {
        VStack(spacing: 18) {
            Image("BookCover")
                .resizable()
                .scaledToFill()
                .frame(width: 110, height: 110)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(theme.glassStroke, lineWidth: 1))

            Text("暂无本地音频")
                .font(.title3.bold())
                .foregroundColor(theme.textPrimary)

            Text("支持 .m4a、.mp3、.flac、.wav、.aac、.m4b。\n您可以从手机「文件」导入整个文件夹，或用 Wi-Fi 无线传书。")
                .font(.subheadline)
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            VStack(spacing: 10) {
                Button {
                    importTargetFolder = nil
                    showFolderImporter = true
                } label: {
                    Label("从「文件」选择整个文件夹", systemImage: "folder.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    importTargetFolder = nil
                    showAudioFileImporter = true
                } label: {
                    Label("从「文件」选择音频文件", systemImage: "doc.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    showWiFiSheet = true
                } label: {
                    Label("Wi-Fi 无线传书（电脑拖入）", systemImage: "wifi")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .padding(.top, 4)
        }
        .padding(.vertical, 28)
    }
}

struct TrackCollectionView: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager

    let title: String
    let folderNameForImport: String?
    let tracks: [AudioTrack]
    let onPlayStarted: () -> Void
    let onImportFiles: () -> Void
    let onImportFolder: () -> Void

    @State private var searchText = ""
    @State private var trackToAddToPlaylist: AudioTrack?

    private var filteredTracks: [AudioTrack] {
        if searchText.isEmpty { return tracks }
        return tracks.filter { $0.displayTitle.localizedCaseInsensitiveContains(searchText) }
    }

    private var currentPlayingIndexInList: Int? {
        guard let curPath = player.currentTrack?.relativePath else { return nil }
        return filteredTracks.firstIndex { $0.relativePath == curPath }
    }

    var body: some View {
        let _ = library.progressRevision
        let theme = themeManager.theme

        ScrollViewReader { proxy in
            List {
                if !filteredTracks.isEmpty {
                    Section {
                        Button {
                            let startIdx = player.playMode == .reverse ? filteredTracks.count - 1 : 0
                            player.playQueue(filteredTracks, startingAt: startIdx)
                            onPlayStarted()
                        } label: {
                            HStack {
                                Image(systemName: "play.fill")
                                Text("\(player.playMode.title)全部 (\(filteredTracks.count) 集)")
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

                Section(filteredTracks.isEmpty ? "章节列表" : "章节列表（共 \(filteredTracks.count) 集）") {
                    if filteredTracks.isEmpty {
                        Text("该文件夹暂无音频，点击右上角即可导入")
                            .foregroundColor(theme.textSecondary)
                            .font(.subheadline)
                            .listRowBackground(theme.glassFill)
                    } else {
                        ForEach(Array(filteredTracks.indices), id: \.self) { idx in
                            let track = filteredTracks[idx]
                            let isCurrent = player.currentTrack?.relativePath == track.relativePath
                            TrackRowView(
                                track: track,
                                episodeNumber: idx + 1,
                                isCurrent: isCurrent,
                                isPlaying: player.isPlaying,
                                savedPosition: PersistenceStore.shared.savedPosition(for: track.relativePath),
                                theme: theme,
                                onPlay: {
                                    player.playQueue(filteredTracks, startingAt: idx)
                                    onPlayStarted()
                                },
                                onDelete: {
                                    library.deleteTrack(track)
                                }
                            )
                            .id(track.id)
                            .listRowBackground(isCurrent ? theme.accent.opacity(0.14) : theme.glassFill)
                            .contextMenu {
                                Button {
                                    player.playQueue(filteredTracks, startingAt: idx)
                                    onPlayStarted()
                                } label: {
                                    Label("从本集开始播放", systemImage: "play.fill")
                                }

                                Button {
                                    player.appendToQueue([track])
                                } label: {
                                    Label("加入当前播放队列", systemImage: "text.append")
                                }

                                Button {
                                    trackToAddToPlaylist = track
                                } label: {
                                    Label("添加到自建播放列表", systemImage: "plus.rectangle.on.folder")
                                }

                                if PersistenceStore.shared.savedPosition(for: track.relativePath) > 1.0 {
                                    Button {
                                        library.clearProgress(for: track)
                                    } label: {
                                        Label("清除断点进度", systemImage: "arrow.counterclockwise")
                                    }
                                }

                                Divider()

                                Button(role: .destructive) {
                                    library.deleteTrack(track)
                                } label: {
                                    Label("删除文件", systemImage: "trash")
                                }
                            }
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
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "筛选集数")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button {
                        onImportFiles()
                    } label: {
                        Label("导入音频到此目录", systemImage: "doc.badge.plus")
                    }
                    Button {
                        onImportFolder()
                    } label: {
                        Label("导入文件夹", systemImage: "folder.badge.plus")
                    }
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $trackToAddToPlaylist) { track in
            SelectPlaylistSheet(tracksToAdd: [track])
                .presentationDetents([.medium])
        }
    }

    private func jumpToCurrent(proxy: ScrollViewProxy) {
        guard let cur = currentPlayingIndexInList, filteredTracks.indices.contains(cur) else { return }
        let targetID = filteredTracks[cur].id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation {
                proxy.scrollTo(targetID, anchor: .center)
            }
        }
    }
}

struct TrackRowView: View {
    let track: AudioTrack
    var episodeNumber: Int? = nil
    let isCurrent: Bool
    let isPlaying: Bool
    let savedPosition: TimeInterval
    let theme: AppTheme
    let onPlay: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onPlay) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isCurrent ? theme.accent.opacity(0.22) : theme.glassFillElevated)
                        .frame(width: 40, height: 40)

                    if isCurrent {
                        Image(systemName: isPlaying ? "waveform" : "pause.fill")
                            .foregroundColor(theme.accent)
                    } else if let episodeNumber {
                        Text("\(episodeNumber)")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundColor(theme.textSecondary)
                    } else {
                        Image(systemName: "music.note")
                            .foregroundColor(theme.textSecondary)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(track.displayTitle)
                        .font(.subheadline.weight(isCurrent ? .bold : .medium))
                        .foregroundColor(isCurrent ? theme.accent : theme.textPrimary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        if track.duration > 0 {
                            Text(TimeFormatter.format(track.duration))
                        }

                        Text(track.formattedSize)

                        if savedPosition > 1.0 && !isCurrent {
                            Text("已听 \(TimeFormatter.format(savedPosition))")
                                .foregroundColor(theme.accent)
                        }
                    }
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
                }

                Spacer()
            }
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing) {
            Button("删除", role: .destructive, action: onDelete)
        }
    }
}

struct SelectPlaylistSheet: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.dismiss) private var dismiss
    let tracksToAdd: [AudioTrack]
    @State private var showCreateAlert = false
    @State private var newName = ""

    var body: some View {
        let theme = themeManager.theme
        NavigationStack {
            List {
                if library.customPlaylists.isEmpty {
                    Text("还没有自建播放列表，点击右上角新建一个。")
                        .foregroundColor(theme.textSecondary)
                        .listRowBackground(theme.glassFill)
                } else {
                    ForEach(library.customPlaylists) { playlist in
                        Button {
                            library.addTracks(tracksToAdd, toPlaylist: playlist.id)
                            dismiss()
                        } label: {
                            HStack {
                                Label(playlist.name, systemImage: "music.note.list")
                                Spacer()
                                Text("\(playlist.trackRelativePaths.count) 集")
                                    .font(.caption)
                                    .foregroundColor(theme.textSecondary)
                            }
                        }
                        .listRowBackground(theme.glassFill)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
            .navigationTitle("添加到播放列表")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        newName = ""
                        showCreateAlert = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .alert("新建播放列表", isPresented: $showCreateAlert) {
                TextField("例如：睡前听书", text: $newName)
                Button("取消", role: .cancel) {}
                Button("创建并添加") {
                    library.createPlaylist(name: newName)
                    if let created = library.customPlaylists.last {
                        library.addTracks(tracksToAdd, toPlaylist: created.id)
                        dismiss()
                    }
                }
            }
        }
    }
}
