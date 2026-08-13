# Harness Launcher

![Harness Launcher：给小白使用的 DeepSeek Harness 启动器](docs/cover.png)

一个面向小白用户的 macOS DeepSeek Harness 启动器。

不用安装 Git、Node.js 或 pnpm，也不用打开终端输入命令。下载应用、选择工作文件夹、点击启动，即可进入 DeepSeek Harness WebUI。

> 这是独立的社区项目，不是 DeepSeek 官方产品。

## 下载

[前往 GitHub Releases 下载最新的 macOS 安装包](https://github.com/Githun1314/deepseek-harness-launcher/releases/latest)

目前提供 Apple 芯片（arm64）macOS 内测版，系统要求 macOS 13 或更高版本。

## 第一次打开

当前内测包没有 Apple Developer ID 签名，macOS 第一次打开时会进行拦截。安装镜像内附有 `【先看这里】安装说明.html`，跟着图示操作即可：

1. 把 `Harness Launcher.app` 拖入 `Applications`。
2. 从“应用程序”中尝试打开一次，然后关闭系统提示。
3. 打开“系统设置 → 隐私与安全”，找到 Harness Launcher，点击“仍要打开”。

完成后，后续可以正常双击使用。

## 能做什么

- 内置兼容的 Node.js 运行环境和固定版本的 `@deepseek-ai/dsh`
- 选择自己的工作文件夹
- 一键启动、停止和重新启动 DeepSeek Harness
- 直接在应用内加载 Harness WebUI
- 随时在系统浏览器中打开
- 启动器面板可收起，并融入 Harness 侧边栏
- 提供 DeepSeek API 充值、创建密钥和配置的中文新手指南
- 诊断信息自动隐藏常见 API Key 格式

## API Key 与隐私

Harness Launcher 不读取或保存你的 DeepSeek API Key。密钥由本机 DeepSeek Harness 的凭证系统管理。

工作区由用户主动选择；应用数据保存在本机的：

```text
~/Library/Application Support/HarnessLauncher
```

## 从源码构建

需要 macOS 13 或更高版本、Swift、Node.js 和 npm：

```bash
./scripts/package-macos.sh
```

脚本会安装锁定的 Harness 运行依赖、编译 SwiftUI 应用，并在仓库同级的 `outputs` 目录生成 ZIP 和 DMG。生成物使用 ad-hoc 签名，仅适合内测；正式公开分发需要 Apple Developer ID 签名和公证。

## 开源与声明

启动器源码使用 MIT License。DeepSeek Harness 使用 MIT License，其许可证和第三方声明随源码及安装包附带。

DeepSeek、DeepSeek Harness 及相关标识属于其各自权利人。本项目仅用于降低 DeepSeek Harness 的本地安装和启动门槛。
