import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer
    let onPlayStarted: () -> Void

    @State private var showAudioFileImporter = false
    @State private var showFolderImporter = false
    @State private var importTargetFolder: String? = nil
    @State private var showWiFiSheet = false
    @State private var showNewFolderAlert = false
    @State private var newFolderName = ""
    @State private var searchText = ""

    var body: some View {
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
                }

                if library.allTracks.isEmpty && library.folders.isEmpty {
                    Section {
                        emptyLibraryCard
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
                                    Image(systemName: "music.note.list")
                                        .font(.title3)
                                        .foregroundColor(.accentColor)
                                        .frame(width: 34)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("全部音频")
                                            .font(.headline)
                                        Text("共 \(library.allTracks.count) 个文件")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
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
                                        Image(systemName: folder.name.isEmpty ? "tray.full.fill" : "folder.fill")
                                            .font(.title3)
                                            .foregroundColor(.accentColor)
                                            .frame(width: 34)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(folder.displayName)
                                                .font(.headline)
                                                .lineLimit(1)
                                            Text("\(folder.tracks.count) 集")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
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

    private var emptyLibraryCard: some View {
        VStack(spacing: 18) {
            Image(systemName: "books.vertical")
                .font(.system(size: 56))
                .foregroundColor(.accentColor)

            Text("暂无本地音频")
                .font(.title3.bold())

            Text("支持 .m4a、.mp3、.flac、.wav、.aac、.m4b。\n您可以从手机「文件」导入整个文件夹，或用 Wi-Fi 无线传书。")
                .font(.subheadline)
                .foregroundColor(.secondary)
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

    var body: some View {
        let _ = library.progressRevision
        List {
            if !filteredTracks.isEmpty {
                Section {
                    Button {
                        player.playQueue(filteredTracks, startingAt: 0)
                        onPlayStarted()
                    } label: {
                        HStack {
                            Image(systemName: "play.fill")
                            Text("播放全部 (\(filteredTracks.count) 集)")
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(.accentColor)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 4)
                    }
                }
            }

            Section {
                if filteredTracks.isEmpty {
                    Text("该文件夹暂无音频，点击右上角即可导入")
                        .foregroundColor(.secondary)
                        .font(.subheadline)
                } else {
                    ForEach(filteredTracks) { track in
                        TrackRowView(
                            track: track,
                            isCurrent: player.currentTrack?.relativePath == track.relativePath,
                            isPlaying: player.isPlaying,
                            savedPosition: PersistenceStore.shared.savedPosition(for: track.relativePath),
                            onPlay: {
                                if let idx = filteredTracks.firstIndex(of: track) {
                                    player.playQueue(filteredTracks, startingAt: idx)
                                    onPlayStarted()
                                }
                            },
                            onDelete: {
                                library.deleteTrack(track)
                            }
                        )
                        .contextMenu {
                            Button {
                                if let idx = filteredTracks.firstIndex(of: track) {
                                    player.playQueue(filteredTracks, startingAt: idx)
                                    onPlayStarted()
                                }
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
}

struct TrackRowView: View {
    let track: AudioTrack
    let isCurrent: Bool
    let isPlaying: Bool
    let savedPosition: TimeInterval
    let onPlay: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onPlay) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(isCurrent ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.14))
                        .frame(width: 40, height: 40)

                    Image(systemName: isCurrent ? (isPlaying ? "waveform" : "pause.fill") : "music.note")
                        .foregroundColor(isCurrent ? .accentColor : .secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(track.displayTitle)
                        .font(.subheadline.weight(isCurrent ? .bold : .medium))
                        .foregroundColor(isCurrent ? .accentColor : .primary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Text(track.fileExtension)
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.18))
                            .clipShape(RoundedRectangle(cornerRadius: 4))

                        if track.duration > 0 {
                            Text(TimeFormatter.format(track.duration))
                        }

                        Text(track.formattedSize)

                        if savedPosition > 1.0 && !isCurrent {
                            Text("已听 \(TimeFormatter.format(savedPosition))")
                                .foregroundColor(.accentColor)
                        }
                    }
                    .font(.caption2)
                    .foregroundColor(.secondary)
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
    @Environment(\.dismiss) private var dismiss
    let tracksToAdd: [AudioTrack]
    @State private var showCreateAlert = false
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                if library.customPlaylists.isEmpty {
                    Text("还没有自建播放列表，点击右上角新建一个。")
                        .foregroundColor(.secondary)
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
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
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
