import SwiftUI

struct APIGuideView: View {
    @Environment(\.dismiss) private var dismiss

    private let topUpURL = URL(string: "https://platform.deepseek.com/top_up")!
    private let apiKeysURL = URL(string: "https://platform.deepseek.com/api_keys")!
    private let apiDocsURL = URL(string: "https://api-docs.deepseek.com/")!

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    guideStep(
                        number: 1,
                        title: "登录并充值（如需）",
                        detail: "进入 DeepSeek 开放平台查看余额。余额不足时再充值；API 按实际用量计费，与 DeepSeek 网页版服务分开。",
                        linkTitle: "打开充值页面",
                        destination: topUpURL
                    )

                    guideStep(
                        number: 2,
                        title: "创建 API Key",
                        detail: "在 API Keys 页面创建一枚密钥并妥善保存。不要把密钥发给别人，也不要粘贴到聊天内容里。",
                        linkTitle: "创建 API Key",
                        destination: apiKeysURL
                    )

                    guideStep(
                        number: 3,
                        title: "回到 Harness 完成配置",
                        detail: "首次启动时可直接在引导框中粘贴。之后也可以打开 Harness 左下角的“设置”→“模型”→“DeepSeek”，填写 API 密钥并保存。",
                        linkTitle: nil,
                        destination: nil
                    )

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(.green)
                        Text("启动器不会读取或保存你的 API Key。密钥由本机 Harness 的凭证系统管理。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }

            Divider()

            HStack {
                Link(destination: apiDocsURL) {
                    Label("查看官方 API 文档", systemImage: "book.closed")
                }
                .buttonStyle(.link)

                Spacer()

                Button("完成") { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
            .padding(20)
        }
        .frame(width: 620, height: 640)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.accentColor.opacity(0.12))
                Image(systemName: "key.horizontal.fill")
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 5) {
                Text("DeepSeek API 新手指南")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                Text("按顺序完成充值、创建密钥和 Harness 配置。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")
        }
        .padding(24)
        .background(.thinMaterial)
    }

    private func guideStep(
        number: Int,
        title: String,
        detail: String,
        linkTitle: String?,
        destination: URL?
    ) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(String(number))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Color.accentColor, in: Circle())

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let linkTitle, let destination {
                    Link(destination: destination) {
                        Label(linkTitle, systemImage: "arrow.up.right.square")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color(nsColor: .separatorColor).opacity(0.55), lineWidth: 0.75)
        }
    }
}
