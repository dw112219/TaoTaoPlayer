import Foundation
import Network
import Darwin
import UIKit

@MainActor
final class WiFiUploadServer: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var serverURLString: String?
    @Published private(set) var uploadedCount = 0
    @Published private(set) var lastUploadedFileName: String?
    @Published var errorMessage: String?

    private var listener: NWListener?
    nonisolated private let serverQueue = DispatchQueue(label: "com.taotao.wifi.upload")
    private weak var libraryManager: LibraryManager?

    func start(libraryManager: LibraryManager) {
        guard !isRunning else { return }
        self.libraryManager = libraryManager
        self.errorMessage = nil

        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let port = NWEndpoint.Port(rawValue: 8080) ?? .any
            let newListener = try NWListener(using: params, on: port)
            newListener.service = NWListener.Service(name: "Tao Player", type: "_http._tcp")

            newListener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    switch state {
                    case .ready:
                        self.isRunning = true
                        let actualPort = self.listener?.port?.rawValue ?? 8080
                        if let ip = Self.localWiFiIPAddress() {
                            self.serverURLString = "http://\(ip):\(actualPort)"
                        } else {
                            self.serverURLString = "请先确保 iPhone 已连接 Wi-Fi（端口 \(actualPort)）"
                        }
                        UIApplication.shared.isIdleTimerDisabled = true
                    case .failed(let error):
                        self.isRunning = false
                        self.serverURLString = nil
                        self.errorMessage = "启动传书服务失败：\(error.localizedDescription)"
                        UIApplication.shared.isIdleTimerDisabled = false
                    case .cancelled:
                        self.isRunning = false
                        self.serverURLString = nil
                        UIApplication.shared.isIdleTimerDisabled = false
                    default:
                        break
                    }
                }
            }

            newListener.newConnectionHandler = { [weak self] connection in
                guard let self else { return }
                self.handleConnection(connection)
            }

            self.listener = newListener
            newListener.start(queue: serverQueue)
        } catch {
            errorMessage = "无法创建局域网监听：\(error.localizedDescription)"
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        isRunning = false
        serverURLString = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    nonisolated private func handleConnection(_ connection: NWConnection) {
        let session = UploadConnectionSession(
            connection: connection,
            queue: serverQueue,
            onFileUploaded: { [weak self] fileName in
                Task { @MainActor [weak self] in
                    self?.uploadedCount += 1
                    self?.lastUploadedFileName = fileName
                    self?.libraryManager?.reloadLibrary()
                }
            }
        )
        session.start()
    }

    nonisolated static func localWiFiIPAddress() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            guard let addr = interface.ifa_addr, let ifaName = interface.ifa_name else { continue }
            let addrFamily = addr.pointee.sa_family
            if addrFamily == UInt8(AF_INET) {
                let name = String(cString: ifaName)
                if name == "en0" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(
                        addr,
                        socklen_t(addr.pointee.sa_len),
                        &hostname,
                        socklen_t(hostname.count),
                        nil,
                        0,
                        NI_NUMERICHOST
                    )
                    let ip = String(cString: hostname)
                    if !ip.isEmpty && ip != "0.0.0.0" {
                        address = ip
                        break
                    }
                }
            }
        }
        return address
    }
}

private final class UploadConnectionSession: @unchecked Sendable {
    private let connection: NWConnection
    private let queue: DispatchQueue
    private let onFileUploaded: @Sendable (String) -> Void

    private var buffer = Data()
    private var headerParsed = false
    private var method = ""
    private var rawTarget = "/"
    private var expectedBodyLength: Int64 = 0
    private var receivedBodyBytes: Int64 = 0

    private var tempFileURL: URL?
    private var destFileURL: URL?
    private var fileHandle: FileHandle?

    init(
        connection: NWConnection,
        queue: DispatchQueue,
        onFileUploaded: @escaping @Sendable (String) -> Void
    ) {
        self.connection = connection
        self.queue = queue
        self.onFileUploaded = onFileUploaded
    }

    func start() {
        connection.start(queue: queue)
        receiveNext()
    }

    private func receiveNext() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let error {
                _ = error
                self.cleanupTempFile()
                self.connection.cancel()
                return
            }

            if let data, !data.isEmpty {
                self.processChunk(data)
            }

            if isComplete {
                if self.headerParsed && self.method == "POST" && self.receivedBodyBytes < self.expectedBodyLength {
                    self.cleanupTempFile()
                    self.sendResponse(status: "400 Bad Request", contentType: "application/json; charset=utf-8", body: Data("{\"error\":\"连接中断\"}".utf8))
                }
                return
            }

            if !self.headerParsed || (self.method == "POST" && self.receivedBodyBytes < self.expectedBodyLength) {
                self.receiveNext()
            }
        }
    }

    private func processChunk(_ data: Data) {
        if !headerParsed {
            buffer.append(data)
            let delimiter = Data("\r\n\r\n".utf8)
            guard let range = buffer.range(of: delimiter) else {
                if buffer.count > 65536 {
                    sendResponse(status: "431 Request Header Fields Too Large", contentType: "text/plain", body: Data("Header too large".utf8))
                }
                return
            }

            let headerData = buffer.subdata(in: 0..<range.lowerBound)
            let remainder = buffer.subdata(in: range.upperBound..<buffer.count)
            buffer.removeAll(keepingCapacity: false)

            guard let headerString = String(data: headerData, encoding: .utf8) else {
                sendResponse(status: "400 Bad Request", contentType: "text/plain", body: Data("Invalid header".utf8))
                return
            }

            let lines = headerString.components(separatedBy: "\r\n")
            guard let requestLine = lines.first else {
                sendResponse(status: "400 Bad Request", contentType: "text/plain", body: Data("Empty request".utf8))
                return
            }
            let parts = requestLine.split(separator: " ")
            guard parts.count >= 2 else {
                sendResponse(status: "400 Bad Request", contentType: "text/plain", body: Data("Malformed request".utf8))
                return
            }

            method = String(parts[0]).uppercased()
            rawTarget = String(parts[1])

            for line in lines.dropFirst() {
                if let colonIdx = line.firstIndex(of: ":") {
                    let key = line[..<colonIdx].trimmingCharacters(in: .whitespaces).lowercased()
                    let val = line[line.index(after: colonIdx)...].trimmingCharacters(in: .whitespaces)
                    if key == "content-length", let len = Int64(val) {
                        expectedBodyLength = len
                    }
                }
            }

            headerParsed = true

            if method == "GET" {
                handleGET(target: rawTarget)
                return
            } else if method == "POST" {
                beginUpload(target: rawTarget, initialBody: remainder)
                return
            } else {
                sendResponse(status: "405 Method Not Allowed", contentType: "text/plain", body: Data("Method not allowed".utf8))
                return
            }
        } else if method == "POST" {
            appendBodyData(data)
        }
    }

    private func handleGET(target: String) {
        if target.hasPrefix("/api/folders") {
            let docs = LibraryManager.documentsURL
            let items = (try? FileManager.default.contentsOfDirectory(
                at: docs,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )) ?? []
            let folders = items.compactMap { url -> String? in
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                return (isDir && url.lastPathComponent != "Inbox") ? url.lastPathComponent : nil
            }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            let json = (try? JSONSerialization.data(withJSONObject: folders)) ?? Data("[]".utf8)
            sendResponse(status: "200 OK", contentType: "application/json; charset=utf-8", body: json)
            return
        }

        let html = Self.uploadHTMLPage
        sendResponse(status: "200 OK", contentType: "text/html; charset=utf-8", body: Data(html.utf8))
    }

    private func beginUpload(target: String, initialBody: Data) {
        guard let comps = URLComponents(string: "http://localhost" + target),
              comps.path == "/upload" else {
            sendResponse(status: "404 Not Found", contentType: "text/plain", body: Data("Not found".utf8))
            return
        }

        let queryMap = Dictionary(
            (comps.queryItems ?? []).compactMap { item in
                item.value.map { (item.name, $0) }
            },
            uniquingKeysWith: { _, last in last }
        )

        let rawName = queryMap["name"] ?? "audio_\(Int(Date().timeIntervalSince1970)).m4a"
        let cleanName = (rawName as NSString).lastPathComponent
        let ext = (cleanName as NSString).pathExtension.lowercased()

        if ext == "wma" {
            sendResponse(
                status: "400 Bad Request",
                contentType: "application/json; charset=utf-8",
                body: Data("{\"error\":\"不支持 .wma，请先在电脑转换为 .m4a 或 .mp3\"}".utf8)
            )
            return
        }

        guard LibraryManager.supportedExtensions.contains(ext) else {
            sendResponse(
                status: "400 Bad Request",
                contentType: "application/json; charset=utf-8",
                body: Data("{\"error\":\"不支持的文件格式: .\(ext)\"}".utf8)
            )
            return
        }

        let folderName = LibraryManager.sanitizeFolderName(queryMap["folder"] ?? "")
        let docs = LibraryManager.documentsURL
        let destDir = folderName.isEmpty ? docs : docs.appendingPathComponent(folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)

        let finalDest = LibraryManager.uniqueDestinationURL(for: cleanName, in: destDir)
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + ext)

        FileManager.default.createFile(atPath: tempURL.path, contents: nil)
        guard let handle = try? FileHandle(forWritingTo: tempURL) else {
            sendResponse(status: "500 Internal Server Error", contentType: "text/plain", body: Data("Failed to create file".utf8))
            return
        }

        self.tempFileURL = tempURL
        self.destFileURL = finalDest
        self.fileHandle = handle
        self.receivedBodyBytes = 0

        if !initialBody.isEmpty {
            appendBodyData(initialBody)
        } else if expectedBodyLength == 0 {
            finalizeUpload()
        }
    }

    private func appendBodyData(_ chunk: Data) {
        guard let handle = fileHandle else { return }
        let remaining = expectedBodyLength - receivedBodyBytes
        guard remaining > 0 else {
            finalizeUpload()
            return
        }

        let slice = Int64(chunk.count) > remaining ? chunk.prefix(Int(remaining)) : chunk
        do {
            try handle.write(contentsOf: slice)
            receivedBodyBytes += Int64(slice.count)
            if receivedBodyBytes >= expectedBodyLength {
                finalizeUpload()
            }
        } catch {
            cleanupTempFile()
            sendResponse(status: "500 Internal Server Error", contentType: "text/plain", body: Data("Write error".utf8))
        }
    }

    private func finalizeUpload() {
        try? fileHandle?.close()
        fileHandle = nil

        guard let tempURL = tempFileURL, let destURL = destFileURL else {
            sendResponse(status: "500 Internal Server Error", contentType: "text/plain", body: Data("Missing path".utf8))
            return
        }

        do {
            try FileManager.default.moveItem(at: tempURL, to: destURL)
            tempFileURL = nil
            onFileUploaded(destURL.lastPathComponent)
            sendResponse(
                status: "200 OK",
                contentType: "application/json; charset=utf-8",
                body: Data("{\"ok\":true}".utf8)
            )
        } catch {
            cleanupTempFile()
            sendResponse(status: "500 Internal Server Error", contentType: "text/plain", body: Data("Move failed".utf8))
        }
    }

    private func cleanupTempFile() {
        try? fileHandle?.close()
        fileHandle = nil
        if let tempURL = tempFileURL {
            try? FileManager.default.removeItem(at: tempURL)
            tempFileURL = nil
        }
    }

    private func sendResponse(status: String, contentType: String, body: Data) {
        let header = "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\nContent-Length: \(body.count)\r\nConnection: close\r\nAccess-Control-Allow-Origin: *\r\n\r\n"
        var payload = Data(header.utf8)
        payload.append(body)
        connection.send(content: payload, completion: .contentProcessed { [weak self] _ in
            self?.connection.cancel()
        })
    }

    private static let uploadHTMLPage = """
    <!DOCTYPE html>
    <html lang="zh-CN">
    <head>
      <meta charset="UTF-8" />
      <meta name="viewport" content="width=device-width, initial-scale=1.0" />
      <title>Tao Player - Wi-Fi 传书</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; background: #101322; color: #f3f4f6; margin: 0; padding: 24px; }
        .card { max-width: 680px; margin: 0 auto; background: #1a1f36; border-radius: 16px; padding: 24px; box-shadow: 0 12px 32px rgba(0,0,0,0.35); }
        h1 { margin-top: 0; font-size: 22px; color: #ffd678; }
        p.sub { color: #9ca3af; font-size: 14px; line-height: 1.6; }
        label { display: block; margin: 16px 0 6px; font-size: 14px; color: #d1d5db; }
        input[type=text] { width: 100%; box-sizing: border-box; padding: 10px 12px; border-radius: 10px; border: 1px solid #374151; background: #0f1320; color: #fff; font-size: 15px; }
        .dropzone { margin-top: 18px; border: 2px dashed #4b5563; border-radius: 14px; padding: 32px 16px; text-align: center; background: #13182b; cursor: pointer; transition: border-color 0.2s; }
        .dropzone.drag { border-color: #ffd678; background: #1d2340; }
        .btn-row { display: flex; gap: 12px; justify-content: center; flex-wrap: wrap; margin-top: 14px; }
        button { background: #e08e26; color: #fff; border: none; border-radius: 10px; padding: 10px 16px; font-size: 14px; font-weight: 600; cursor: pointer; }
        button.secondary { background: #374151; }
        #log { margin-top: 18px; max-height: 280px; overflow-y: auto; font-size: 13px; background: #0f1320; border-radius: 10px; padding: 12px; }
        .ok { color: #34d399; } .err { color: #f87171; } .info { color: #93c5fd; }
      </style>
    </head>
    <body>
      <div class="card">
        <h1>Tao Player · Wi-Fi 无线传书</h1>
        <p class="sub">支持格式：.m4a、.mp3、.flac、.wav、.aac、.m4b。上传期间请保持 iPhone 屏幕常亮。</p>
        <label for="folder">保存到文件夹（可输入书名，留空则放在根目录）：</label>
        <input id="folder" type="text" placeholder="例如：诡秘之主" />
        <div class="dropzone" id="dropzone">
          <div>将音频文件或整个文件夹拖拽到此处</div>
          <div class="btn-row">
            <button type="button" onclick="document.getElementById('fileInput').click()">选择多个音频文件</button>
            <button type="button" class="secondary" onclick="document.getElementById('dirInput').click()">选择整个文件夹</button>
          </div>
          <input id="fileInput" type="file" multiple accept="audio/*" style="display:none" />
          <input id="dirInput" type="file" webkitdirectory multiple style="display:none" />
        </div>
        <div id="status" style="margin-top:14px;font-size:14px;color:#ffd678;"></div>
        <div id="log"></div>
      </div>
      <script>
        const logEl = document.getElementById('log');
        const statusEl = document.getElementById('status');
        const folderEl = document.getElementById('folder');
        const dropzone = document.getElementById('dropzone');

        function addLog(msg, cls) {
          const div = document.createElement('div');
          div.className = cls || 'info';
          div.textContent = msg;
          logEl.prepend(div);
        }

        async function uploadFiles(fileList) {
          const files = Array.from(fileList).sort((a, b) => a.name.localeCompare(b.name, undefined, { numeric: true }));
          if (!files.length) return;
          let folder = folderEl.value.trim();
          if (!folder && files[0].webkitRelativePath) {
            const parts = files[0].webkitRelativePath.split('/');
            if (parts.length > 1) folder = parts[0];
          }
          let ok = 0, fail = 0;
          for (let i = 0; i < files.length; i++) {
            const f = files[i];
            statusEl.textContent = `正在上传 ${i + 1} / ${files.length}：${f.name}`;
            try {
              const url = `/upload?folder=${encodeURIComponent(folder)}&name=${encodeURIComponent(f.name)}`;
              const res = await fetch(url, { method: 'POST', body: f });
              if (res.ok) {
                ok++;
                addLog(`✓ ${f.name}`, 'ok');
              } else {
                fail++;
                const data = await res.json().catch(() => ({}));
                addLog(`✗ ${f.name}：${data.error || res.status}`, 'err');
              }
            } catch (e) {
              fail++;
              addLog(`✗ ${f.name}：网络中断`, 'err');
            }
          }
          statusEl.textContent = `完成！成功 ${ok} 个，失败 ${fail} 个`;
        }

        document.getElementById('fileInput').addEventListener('change', e => uploadFiles(e.target.files));
        document.getElementById('dirInput').addEventListener('change', e => uploadFiles(e.target.files));
        dropzone.addEventListener('dragover', e => { e.preventDefault(); dropzone.classList.add('drag'); });
        dropzone.addEventListener('dragleave', () => dropzone.classList.remove('drag'));
        dropzone.addEventListener('drop', e => {
          e.preventDefault();
          dropzone.classList.remove('drag');
          uploadFiles(e.dataTransfer.files);
        });
      </script>
    </body>
    </html>
    """
}
