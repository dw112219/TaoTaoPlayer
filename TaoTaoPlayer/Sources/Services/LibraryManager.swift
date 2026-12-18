import Foundation
import AVFoundation
import CoreMedia
import Combine

struct AudioFolderGroup: Identifiable, Hashable {
    let name: String
    let tracks: [AudioTrack]

    var id: String { name }
    var displayName: String { name.isEmpty ? "根目录音频" : name }
}

@MainActor
final class LibraryManager: ObservableObject {
    nonisolated static let supportedExtensions: Set<String> = [
        "m4a", "mp3", "aac", "wav", "flac", "caf", "aiff", "aif", "m4b"
    ]

    nonisolated static var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    @Published private(set) var allTracks: [AudioTrack] = []
    @Published private(set) var folders: [AudioFolderGroup] = []
    @Published var customPlaylists: [CustomPlaylist] = []
    @Published var isImporting: Bool = false
    @Published var importStatusMessage: String?
    @Published var alertMessage: String?
    @Published private(set) var progressRevision: Int = 0

    private var durationCache: [String: TimeInterval] = [:]
    private let durationCacheKey = "tt_durationCache"
    private var durationTask: Task<Void, Never>?

    init() {
        if let cached = UserDefaults.standard.dictionary(forKey: durationCacheKey) as? [String: TimeInterval] {
            durationCache = cached
        }
        customPlaylists = PersistenceStore.shared.customPlaylists
        reloadLibrary()
    }

    deinit {
        durationTask?.cancel()
    }

    // MARK: - Scan & Organize

    func reloadLibrary() {
        let docsURL = Self.documentsURL
        let fm = FileManager.default
        let cacheSnapshot = durationCache

        var scanned: [AudioTrack] = []

        if let enumerator = fm.enumerator(
            at: docsURL,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .isHiddenKey],
            options: [.skipsHiddenFiles]
        ) {
            for case let fileURL as URL in enumerator {
                let ext = fileURL.pathExtension.lowercased()
                guard Self.supportedExtensions.contains(ext) else { continue }

                let relPath = Self.relativePath(of: fileURL, relativeTo: docsURL)
                let folderName = Self.folderName(fromRelativePath: relPath)
                let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey])
                let fileSize = Int64(values?.fileSize ?? 0)
                let cachedDuration = cacheSnapshot[relPath] ?? 0

                let track = AudioTrack(
                    relativePath: relPath,
                    fileName: fileURL.lastPathComponent,
                    folderName: folderName,
                    duration: cachedDuration,
                    fileSize: fileSize
                )
                scanned.append(track)
            }
        }

        scanned.sort { lhs, rhs in
            if lhs.folderName != rhs.folderName {
                return lhs.folderName.localizedStandardCompare(rhs.folderName) == .orderedAscending
            }
            return lhs.fileName.localizedStandardCompare(rhs.fileName) == .orderedAscending
        }

        allTracks = scanned
        rebuildFolderGroups()
        loadMissingDurations(for: scanned)
    }

    private func rebuildFolderGroups() {
        let docsURL = Self.documentsURL
        let fm = FileManager.default
        var grouped: [String: [AudioTrack]] = [:]

        // Include empty top-level folders so newly created folders appear in Library
        if let items = try? fm.contentsOfDirectory(
            at: docsURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey],
            options: [.skipsHiddenFiles]
        ) {
            for item in items {
                let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir && item.lastPathComponent != "Inbox" {
                    grouped[item.lastPathComponent] = []
                }
            }
        }

        for track in allTracks {
            grouped[track.folderName, default: []].append(track)
        }

        folders = grouped.map { key, value in
            let sorted = value.sorted {
                $0.fileName.localizedStandardCompare($1.fileName) == .orderedAscending
            }
            return AudioFolderGroup(name: key, tracks: sorted)
        }
        .sorted { lhs, rhs in
            if lhs.name.isEmpty { return false }
            if rhs.name.isEmpty { return true }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private func loadMissingDurations(for tracks: [AudioTrack]) {
        durationTask?.cancel()
        let missing = tracks.filter { $0.duration <= 0 }
        guard !missing.isEmpty else { return }

        durationTask = Task.detached(priority: .utility) { [weak self] in
            var loaded: [String: TimeInterval] = [:]
            for track in missing {
                if Task.isCancelled { return }
                let asset = AVURLAsset(url: track.fileURL)
                if let cmTime = try? await asset.load(.duration) {
                    let secs = CMTimeGetSeconds(cmTime)
                    if secs.isFinite && secs > 0 {
                        loaded[track.relativePath] = secs
                    }
                }
            }
            guard !Task.isCancelled, !loaded.isEmpty else { return }
            let finalLoaded = loaded
            await MainActor.run { [weak self] in
                guard let self else { return }
                for (path, secs) in finalLoaded {
                    self.durationCache[path] = secs
                }
                UserDefaults.standard.set(self.durationCache, forKey: self.durationCacheKey)
                self.allTracks = self.allTracks.map { track in
                    var copy = track
                    if let secs = finalLoaded[track.relativePath] {
                        copy.duration = secs
                    }
                    return copy
                }
                self.rebuildFolderGroups()
            }
        }
    }

    // MARK: - File Import (Files App & Open In URL)

    func importURLs(_ urls: [URL], targetFolder: String? = nil) {
        guard !urls.isEmpty else { return }
        isImporting = true
        importStatusMessage = "正在准备导入..."

        Task.detached(priority: .userInitiated) { [weak self] in
            let fm = FileManager.default
            let docsURL = Self.documentsURL
            var importedCount = 0
            var skippedWmaCount = 0
            var skippedOtherCount = 0

            for rootURL in urls {
                let accessing = rootURL.startAccessingSecurityScopedResource()
                defer {
                    if accessing { rootURL.stopAccessingSecurityScopedResource() }
                }

                let isDir = (try? rootURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir {
                    let folderBaseName = Self.sanitizeFolderName(
                        targetFolder?.isEmpty == false ? targetFolder! : rootURL.lastPathComponent
                    )
                    let destDir = folderBaseName.isEmpty ? docsURL : docsURL.appendingPathComponent(folderBaseName, isDirectory: true)
                    try? fm.createDirectory(at: destDir, withIntermediateDirectories: true)

                    if let enumerator = fm.enumerator(
                        at: rootURL,
                        includingPropertiesForKeys: [.isRegularFileKey, .isHiddenKey],
                        options: [.skipsHiddenFiles]
                    ) {
                        for case let fileURL as URL in enumerator {
                            let isRegular = (try? fileURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
                            guard isRegular else { continue }

                            let ext = fileURL.pathExtension.lowercased()
                            if ext == "wma" {
                                skippedWmaCount += 1
                                continue
                            }
                            guard Self.supportedExtensions.contains(ext) else {
                                skippedOtherCount += 1
                                continue
                            }

                            let destURL = Self.uniqueDestinationURL(for: fileURL.lastPathComponent, in: destDir)
                            do {
                                try fm.copyItem(at: fileURL, to: destURL)
                                importedCount += 1
                                let count = importedCount
                                await MainActor.run {
                                    self?.importStatusMessage = "已导入 \(count) 个音频..."
                                }
                            } catch {
                                skippedOtherCount += 1
                            }
                        }
                    }
                } else {
                    let ext = rootURL.pathExtension.lowercased()
                    if ext == "wma" {
                        skippedWmaCount += 1
                        continue
                    }
                    guard Self.supportedExtensions.contains(ext) else {
                        skippedOtherCount += 1
                        continue
                    }

                    let cleanFolder = Self.sanitizeFolderName(targetFolder ?? "")
                    let destDir = cleanFolder.isEmpty ? docsURL : docsURL.appendingPathComponent(cleanFolder, isDirectory: true)
                    try? fm.createDirectory(at: destDir, withIntermediateDirectories: true)

                    let destURL = Self.uniqueDestinationURL(for: rootURL.lastPathComponent, in: destDir)
                    do {
                        try fm.copyItem(at: rootURL, to: destURL)
                        importedCount += 1
                        let count = importedCount
                        await MainActor.run {
                            self?.importStatusMessage = "已导入 \(count) 个音频..."
                        }
                    } catch {
                        skippedOtherCount += 1
                    }
                }
            }

            let finalImported = importedCount
            let finalWma = skippedWmaCount
            let finalOther = skippedOtherCount

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.isImporting = false
                self.importStatusMessage = nil
                self.reloadLibrary()

                if finalWma > 0 {
                    self.alertMessage = "成功导入 \(finalImported) 个音频；跳过了 \(finalWma) 个 .wma 文件（iOS 原生播放器暂不支持直接解码 .wma，请先转换为 .m4a 或 .mp3）。"
                } else if finalImported == 0 && finalOther > 0 {
                    self.alertMessage = "未检测到支持的音频文件（支持 .m4a、.mp3、.flac、.wav、.aac 等）。"
                } else if finalImported > 0 {
                    self.alertMessage = "成功导入 \(finalImported) 个音频文件。"
                }
            }
        }
    }

    func handleIncomingExternalURL(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        if ext == "wma" {
            alertMessage = "不支持直接播放 .wma 文件，请先在电脑转换为 .m4a 或 .mp3 后再导入。"
            return
        }
        guard Self.supportedExtensions.contains(ext) else { return }

        let docsPath = Self.documentsURL.standardizedFileURL.path
        let filePath = url.standardizedFileURL.path

        // If the file is already inside Documents/Inbox, move it to Documents root cleanly
        if filePath.hasPrefix(docsPath) {
            if url.deletingLastPathComponent().lastPathComponent == "Inbox" {
                let dest = Self.uniqueDestinationURL(for: url.lastPathComponent, in: Self.documentsURL)
                try? FileManager.default.moveItem(at: url, to: dest)
            }
            reloadLibrary()
        } else {
            importURLs([url])
        }
    }

    // MARK: - Folder & Track Deletion

    func createFolder(name: String) {
        let clean = Self.sanitizeFolderName(name)
        guard !clean.isEmpty else { return }
        let url = Self.documentsURL.appendingPathComponent(clean, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        reloadLibrary()
    }

    func deleteTrack(_ track: AudioTrack) {
        try? FileManager.default.removeItem(at: track.fileURL)
        durationCache.removeValue(forKey: track.relativePath)
        UserDefaults.standard.set(durationCache, forKey: durationCacheKey)
        cleanupDeletedPathFromPlaylists(track.relativePath)
        reloadLibrary()
    }

    func deleteFolder(_ folderName: String) {
        guard !folderName.isEmpty else { return }
        let folderURL = Self.documentsURL.appendingPathComponent(folderName, isDirectory: true)
        try? FileManager.default.removeItem(at: folderURL)
        let prefix = folderName + "/"
        for key in durationCache.keys where key.hasPrefix(prefix) {
            durationCache.removeValue(forKey: key)
        }
        UserDefaults.standard.set(durationCache, forKey: durationCacheKey)
        reloadLibrary()
    }

    func clearProgress(for track: AudioTrack) {
        PersistenceStore.shared.savePosition(0, for: track.relativePath)
        progressRevision &+= 1
    }

    // MARK: - Custom Playlists

    func createPlaylist(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        customPlaylists.append(CustomPlaylist(name: trimmed))
        savePlaylists()
    }

    func renamePlaylist(id: UUID, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = customPlaylists.firstIndex(where: { $0.id == id }) else { return }
        customPlaylists[idx].name = trimmed
        savePlaylists()
    }

    func deletePlaylist(id: UUID) {
        customPlaylists.removeAll { $0.id == id }
        savePlaylists()
    }

    func addTracks(_ tracks: [AudioTrack], toPlaylist playlistID: UUID) {
        guard let idx = customPlaylists.firstIndex(where: { $0.id == playlistID }) else { return }
        let existing = Set(customPlaylists[idx].trackRelativePaths)
        let newPaths = tracks.map(\.relativePath).filter { !existing.contains($0) }
        customPlaylists[idx].trackRelativePaths.append(contentsOf: newPaths)
        savePlaylists()
    }

    func removeTracks(at offsets: IndexSet, fromPlaylist playlistID: UUID) {
        guard let idx = customPlaylists.firstIndex(where: { $0.id == playlistID }) else { return }
        for offset in offsets.sorted(by: >) {
            if customPlaylists[idx].trackRelativePaths.indices.contains(offset) {
                customPlaylists[idx].trackRelativePaths.remove(at: offset)
            }
        }
        savePlaylists()
    }

    func moveTracks(from source: IndexSet, to destination: Int, inPlaylist playlistID: UUID) {
        guard let idx = customPlaylists.firstIndex(where: { $0.id == playlistID }) else { return }
        customPlaylists[idx].trackRelativePaths.move(fromOffsets: source, toOffset: destination)
        savePlaylists()
    }

    func resolvedTracks(for playlist: CustomPlaylist) -> [AudioTrack] {
        let map = Dictionary(allTracks.map { ($0.relativePath, $0) }, uniquingKeysWith: { first, _ in first })
        return playlist.trackRelativePaths.compactMap { map[$0] }
    }

    private func cleanupDeletedPathFromPlaylists(_ path: String) {
        var changed = false
        for i in customPlaylists.indices {
            let before = customPlaylists[i].trackRelativePaths.count
            customPlaylists[i].trackRelativePaths.removeAll { $0 == path }
            if customPlaylists[i].trackRelativePaths.count != before {
                changed = true
            }
        }
        if changed {
            savePlaylists()
        }
    }

    private func savePlaylists() {
        PersistenceStore.shared.customPlaylists = customPlaylists
    }

    // MARK: - Path Helpers

    nonisolated static func relativePath(of fileURL: URL, relativeTo baseURL: URL) -> String {
        let basePath = baseURL.standardizedFileURL.path
        let filePath = fileURL.standardizedFileURL.path
        if filePath.hasPrefix(basePath) {
            var rel = String(filePath.dropFirst(basePath.count))
            if rel.hasPrefix("/") { rel.removeFirst() }
            return rel
        }
        return fileURL.lastPathComponent
    }

    nonisolated static func folderName(fromRelativePath relPath: String) -> String {
        let comps = relPath.split(separator: "/")
        if comps.count <= 1 {
            return ""
        }
        return comps.dropLast().joined(separator: "/")
    }

    nonisolated static func sanitizeFolderName(_ name: String) -> String {
        let cleaned = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "..", with: "")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
        return cleaned
    }

    nonisolated static func uniqueDestinationURL(for fileName: String, in directory: URL) -> URL {
        let fm = FileManager.default
        let candidate = directory.appendingPathComponent(fileName)
        if !fm.fileExists(atPath: candidate.path) {
            return candidate
        }
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        var index = 1
        while true {
            let nextName = ext.isEmpty ? "\(base) (\(index))" : "\(base) (\(index)).\(ext)"
            let nextURL = directory.appendingPathComponent(nextName)
            if !fm.fileExists(atPath: nextURL.path) {
                return nextURL
            }
            index += 1
        }
    }
}
