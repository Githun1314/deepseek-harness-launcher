import AppKit
import SwiftUI

struct LauncherView: View {
    @EnvironmentObject private var launcher: LauncherModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var showDiagnostics = false
    @State private var showAPIGuide = false
    @State private var sidebarCollapsed = false

    private let sidebarWidth: CGFloat = 332

    var body: some View {
        HStack(spacing: 0) {
            if !sidebarCollapsed {
                sidebar
                    .frame(width: sidebarWidth)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                Divider().opacity(0.55)
            }

            content
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.easeInOut(duration: 0.22), value: sidebarCollapsed)
        .onChange(of: launcher.state) { state in
            if state == .running {
                sidebarCollapsed = true
            } else if state == .ready || state.isFailure {
                sidebarCollapsed = false
            }
        }
        .sheet(isPresented: $showAPIGuide) {
            APIGuideView()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
                .padding(.horizontal, 24)
                .padding(.top, 58)

            statusCard
                .padding(.horizontal, 18)
                .padding(.top, 28)

            workspaceCard
                .padding(.horizontal, 18)
                .padding(.top, 14)

            apiGuideCard
                .padding(.horizontal, 18)
                .padding(.top, 14)

            actionArea
                .padding(.horizontal, 18)
                .padding(.top, 18)

            Spacer(minLength: 20)

            VStack(alignment: .leading, spacing: 10) {
                Button {
                    showDiagnostics.toggle()
                } label: {
                    Label("诊断信息", systemImage: "stethoscope")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showDiagnostics, arrowEdge: .trailing) {
                    diagnostics
                }

                Label("本地运行 · 数据保存在本机", systemImage: "lock.shield")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .background(sidebarBackground)
    }

    private var sidebarBackground: some View {
        Color(
            red: colorScheme == .dark ? 27 / 255 : 249 / 255,
            green: colorScheme == .dark ? 27 / 255 : 250 / 255,
            blue: colorScheme == .dark ? 28 / 255 : 251 / 255
        )
    }

    private var brand: some View {
        HStack(spacing: 13) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .scaledToFit()
                .frame(width: 48, height: 48)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.12), radius: 8, y: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text("Harness Launcher")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Text("让 DeepSeek Harness 开箱即用")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if launcher.state == .running {
                Button {
                    sidebarCollapsed = true
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 15, weight: .medium))
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .help("收起启动器侧栏")
                .accessibilityLabel("收起启动器侧栏")
            }
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                statusDot
                Text(launcher.state.title)
                    .font(.headline)
                Spacer()
                if launcher.state == .starting || launcher.state == .stopping {
                    ProgressView().controlSize(.small)
                }
            }
            Text(launcher.statusDetail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .textSelection(.enabled)
        }
        .padding(16)
        .background(
            Color(nsColor: .controlBackgroundColor).opacity(colorScheme == .dark ? 0.82 : 0.78),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color(nsColor: .separatorColor).opacity(0.55), lineWidth: 0.75)
        }
    }

    private var statusDot: some View {
        Circle()
            .fill(statusColor)
            .frame(width: 10, height: 10)
            .shadow(color: statusColor.opacity(0.45), radius: 4)
    }

    private var statusColor: Color {
        switch launcher.state {
        case .running: return .green
        case .starting, .stopping: return .orange
        case .failed: return .red
        case .ready: return .blue
        }
    }

    private var workspaceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("工作文件夹", systemImage: "folder.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(workspaceDisplayName)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
            if !launcher.workspacePath.isEmpty {
                Text(launcher.workspacePath)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            Button(launcher.workspacePath.isEmpty ? "选择文件夹" : "更换文件夹") {
                launcher.chooseWorkspace()
            }
            .buttonStyle(.link)
            .disabled(launcher.canStop)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            Color(nsColor: .controlBackgroundColor).opacity(colorScheme == .dark ? 0.68 : 0.58),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }

    private var apiGuideCard: some View {
        Button {
            showAPIGuide = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.accentColor.opacity(colorScheme == .dark ? 0.19 : 0.12))
                    Image(systemName: "key.horizontal.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 3) {
                    Text("API 充值与配置")
                        .font(.subheadline.weight(.semibold))
                    Text("新手三步指南")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(13)
        .background(
            Color(nsColor: .controlBackgroundColor).opacity(colorScheme == .dark ? 0.68 : 0.58),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.accentColor.opacity(colorScheme == .dark ? 0.16 : 0.11), lineWidth: 0.75)
        }
    }

    private var workspaceDisplayName: String {
        guard !launcher.workspacePath.isEmpty else { return "尚未选择" }
        return URL(fileURLWithPath: launcher.workspacePath).lastPathComponent
    }

    @ViewBuilder
    private var actionArea: some View {
        if launcher.canStop {
            VStack(spacing: 10) {
                Button {
                    launcher.openInBrowser()
                } label: {
                    Label("在浏览器中打开", systemImage: "safari")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(launcher.serverURL == nil)

                HStack(spacing: 10) {
                    Button("重新启动") { launcher.restart() }
                        .frame(maxWidth: .infinity)
                    Button("停止") { launcher.stop() }
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        } else {
            Button {
                launcher.start()
            } label: {
                Label("启动 DeepSeek Harness", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!launcher.canStart)
        }
    }

    @ViewBuilder
    private var content: some View {
        if let url = launcher.serverURL, launcher.state == .running {
            HarnessWebView(
                url: url,
                showsLauncherControl: sidebarCollapsed,
                onOpenLauncher: { sidebarCollapsed = false }
            )
                .ignoresSafeArea()
        } else {
            WelcomeView(isStarting: launcher.state == .starting)
        }
    }

    private var diagnostics: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("诊断信息")
                    .font(.headline)
                Spacer()
                Button("复制") { launcher.copyDiagnostics() }
            }
            ScrollView {
                Text(launcher.logs.isEmpty ? "还没有运行记录。" : launcher.logs.joined(separator: "\n"))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: 470, height: 260)
        }
        .padding(18)
    }
}

private struct WelcomeView: View {
    let isStarting: Bool

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(nsColor: .windowBackgroundColor), Color.blue.opacity(0.055)],
                startPoint: .top,
                endPoint: .bottomTrailing
            )
            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.08))
                        .frame(width: 150, height: 150)
                    Circle()
                        .stroke(Color.blue.opacity(0.12), lineWidth: 1)
                        .frame(width: 118, height: 118)
                    Image(systemName: isStarting ? "gearshape.2.fill" : "bolt.horizontal.circle.fill")
                        .font(.system(size: 58, weight: .light))
                        .foregroundStyle(
                            LinearGradient(colors: [.blue, .indigo], startPoint: .top, endPoint: .bottom)
                        )
                }

                VStack(spacing: 9) {
                    Text(isStarting ? "正在准备你的本地工作台" : "不用终端，也能使用 Harness")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    Text(isStarting ? "服务启动后会自动出现在这里" : "选择一个工作文件夹，然后点击启动。")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 20) {
                    FeaturePill(icon: "shippingbox.fill", text: "运行环境已内置")
                    FeaturePill(icon: "folder.badge.gearshape", text: "工作区由你选择")
                    FeaturePill(icon: "lock.fill", text: "本地运行")
                }
            }
            .padding(40)
        }
    }
}

private struct FeaturePill: View {
    let icon: String
    let text: String

    var body: some View {
        Label(text, systemImage: icon)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 15)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
    }
}

private struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 11)
            .background(
                LinearGradient(
                    colors: isEnabled ? [Color(red: 0.13, green: 0.39, blue: 0.97), Color(red: 0.12, green: 0.26, blue: 0.72)] : [.gray.opacity(0.6), .gray.opacity(0.7)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
    }
}
