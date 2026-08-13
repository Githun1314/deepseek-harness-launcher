import AppKit
import Combine
import Foundation

@MainActor
final class LauncherModel: ObservableObject {
    enum State: Equatable {
        case ready
        case starting
        case running
        case stopping
        case failed(String)

        var title: String {
            switch self {
            case .ready: return "准备就绪"
            case .starting: return "正在启动"
            case .running: return "正在运行"
            case .stopping: return "正在停止"
            case .failed: return "需要处理"
            }
        }

        var isFailure: Bool {
            if case .failed = self { return true }
            return false
        }
    }

    @Published private(set) var state: State = .ready
    @Published private(set) var serverURL: URL?
    @Published private(set) var logs: [String] = []
    @Published var workspacePath: String

    private var process: Process?
    private var outputPipe: Pipe?
    private var errorPipe: Pipe?
    private var terminationObserver: NSObjectProtocol?
    private var workspaceURL: URL?
    private var accessedWorkspaceURL: URL?

    private let fileManager = FileManager.default
    private let defaults = UserDefaults.standard
    private let workspaceDefaultsKey = "selectedWorkspacePath"
    private let workspaceBookmarkDefaultsKey = "selectedWorkspaceBookmark"

    init() {
        var restoredURL: URL?
        if let bookmark = UserDefaults.standard.data(forKey: workspaceBookmarkDefaultsKey) {
            var stale = false
            restoredURL = try? URL(
                resolvingBookmarkData: bookmark,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            )
            if stale { restoredURL = nil }
        }
        if let restoredURL, FileManager.default.fileExists(atPath: restoredURL.path) {
            workspaceURL = restoredURL
            workspacePath = restoredURL.path
        } else {
            workspaceURL = nil
            workspacePath = ""
        }

        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.process?.terminate() }
        }
    }

    deinit {
        if let terminationObserver {
            NotificationCenter.default.removeObserver(terminationObserver)
        }
        process?.terminate()
        accessedWorkspaceURL?.stopAccessingSecurityScopedResource()
    }

    var canStart: Bool {
        workspaceURL != nil && process == nil && state != .starting
    }

    var canStop: Bool {
        process != nil && (state == .starting || state == .running)
    }

    var statusDetail: String {
        switch state {
        case .ready:
            return workspacePath.isEmpty ? "选择一个文件夹后即可启动" : "Harness 已安装，可以开始使用"
        case .starting:
            return "正在准备本地服务，通常只需几秒"
        case .running:
            return serverURL?.absoluteString ?? "本地服务已经启动"
        case .stopping:
            return "正在安全关闭本地服务"
        case let .failed(message):
            return message
        }
    }

    func chooseWorkspace() {
        let panel = NSOpenPanel()
        panel.title = "选择 Harness 可以工作的文件夹"
        panel.prompt = "选择此文件夹"
        panel.message = "Harness 将在这个文件夹中读取和处理文件。"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        if !workspacePath.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: workspacePath, isDirectory: true)
        }

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let bookmark = try url.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            workspaceURL = url
            workspacePath = url.path
            defaults.set(url.path, forKey: workspaceDefaultsKey)
            defaults.set(bookmark, forKey: workspaceBookmarkDefaultsKey)
            if case .failed = state { state = .ready }
        } catch {
            state = .failed("无法保存这个文件夹的访问授权，请重新选择")
            appendLog("保存文件夹授权失败：\(error.localizedDescription)")
        }
    }

    func start() {
        guard canStart, let workspaceURL else { return }

        do {
            let runtime = try resolveRuntime()
            let home = try prepareHarnessHome()
            if workspaceURL.startAccessingSecurityScopedResource() {
                accessedWorkspaceURL = workspaceURL
            }

            state = .starting
            serverURL = nil
            logs = []
            appendLog("正在启动 DeepSeek Harness…")

            let process = Process()
            let output = Pipe()
            let error = Pipe()
            process.executableURL = runtime.node
            process.arguments = [runtime.cli.path, "web", "--port", "0"]
            process.currentDirectoryURL = workspaceURL
            process.standardOutput = output
            process.standardError = error

            var environment = ProcessInfo.processInfo.environment
            environment["DSH_HOME"] = home.path
            environment["NO_COLOR"] = "1"
            process.environment = environment

            output.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let data = handle.availableData
                guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
                Task { @MainActor in self?.consume(text) }
            }
            error.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let data = handle.availableData
                guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
                Task { @MainActor in self?.consume(text) }
            }

            process.terminationHandler = { [weak self] finished in
                Task { @MainActor in
                    guard let self else { return }
                    self.outputPipe?.fileHandleForReading.readabilityHandler = nil
                    self.errorPipe?.fileHandleForReading.readabilityHandler = nil
                    self.process = nil
                    self.outputPipe = nil
                    self.errorPipe = nil
                    self.serverURL = nil
                    self.releaseWorkspaceAccess()
                    if self.state == .stopping || finished.terminationStatus == 0 {
                        self.state = .ready
                        self.appendLog("Harness 已停止。")
                    } else {
                        self.state = .failed("Harness 未能继续运行，请查看诊断信息后重试")
                        self.appendLog("Harness 已退出，状态码：\(finished.terminationStatus)")
                    }
                }
            }

            try process.run()
            self.process = process
            outputPipe = output
            errorPipe = error
        } catch {
            releaseWorkspaceAccess()
            state = .failed(error.localizedDescription)
            appendLog(error.localizedDescription)
        }
    }

    func stop() {
        guard let process, process.isRunning else {
            self.process = nil
            releaseWorkspaceAccess()
            state = .ready
            serverURL = nil
            return
        }
        state = .stopping
        process.terminate()
    }

    func restart() {
        guard process != nil else {
            start()
            return
        }
        state = .stopping
        let oldProcess = process
        oldProcess?.terminationHandler = { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.process = nil
                self.outputPipe = nil
                self.errorPipe = nil
                self.serverURL = nil
                self.releaseWorkspaceAccess()
                self.state = .ready
                self.start()
            }
        }
        oldProcess?.terminate()
    }

    func openInBrowser() {
        guard let serverURL else { return }
        NSWorkspace.shared.open(serverURL)
    }

    func copyDiagnostics() {
        let body = ([
            "Harness Launcher 0.1.9",
            "状态：\(state.title)",
            "系统：\(ProcessInfo.processInfo.operatingSystemVersionString)",
            "工作目录：\(workspacePath.isEmpty ? "未选择" : workspacePath)",
            "服务地址：\(serverURL?.absoluteString ?? "未启动")",
            "",
        ] + logs.suffix(80)).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(redact(body), forType: .string)
    }

    private func consume(_ text: String) {
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            appendLog(line)
            if let url = localURL(in: line) {
                serverURL = url
                state = .running
            }
        }
    }

    private func localURL(in line: String) -> URL? {
        guard let range = line.range(of: #"http://127\.0\.0\.1:\d+"#, options: .regularExpression) else {
            return nil
        }
        return URL(string: String(line[range]))
    }

    private func appendLog(_ line: String) {
        logs.append(redact(line))
        if logs.count > 200 { logs.removeFirst(logs.count - 200) }
    }

    private func redact(_ text: String) -> String {
        var value = text.replacingOccurrences(
            of: #"sk-[A-Za-z0-9_-]{8,}"#,
            with: "sk-••••••••",
            options: .regularExpression
        )
        value = value.replacingOccurrences(
            of: #"(?i)([A-Z0-9_]*API_KEY\s*[=:]\s*)\S+"#,
            with: "$1••••••••",
            options: .regularExpression
        )
        return value
    }

    private func resolveRuntime() throws -> (node: URL, cli: URL) {
        guard let resources = Bundle.main.resourceURL else {
            throw LauncherError.runtimeMissing
        }
        let node = resources.appendingPathComponent("runtime/bin/node")
        let cli = resources.appendingPathComponent("runtime/app/node_modules/@deepseek-ai/dsh/lib/bin.js")
        guard fileManager.isExecutableFile(atPath: node.path), fileManager.fileExists(atPath: cli.path) else {
            throw LauncherError.runtimeMissing
        }
        return (node, cli)
    }

    private func prepareHarnessHome() throws -> URL {
        guard let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw LauncherError.dataDirectoryUnavailable
        }
        let root = base.appendingPathComponent("HarnessLauncher", isDirectory: true)
        let home = root.appendingPathComponent("dsh-home", isDirectory: true)
        try fileManager.createDirectory(at: home, withIntermediateDirectories: true)
        return home
    }

    private func releaseWorkspaceAccess() {
        accessedWorkspaceURL?.stopAccessingSecurityScopedResource()
        accessedWorkspaceURL = nil
    }
}

private enum LauncherError: LocalizedError {
    case runtimeMissing
    case dataDirectoryUnavailable

    var errorDescription: String? {
        switch self {
        case .runtimeMissing:
            return "没有找到内置的 Harness 运行环境，请重新下载安装包"
        case .dataDirectoryUnavailable:
            return "无法创建本地数据目录，请检查磁盘权限"
        }
    }
}
