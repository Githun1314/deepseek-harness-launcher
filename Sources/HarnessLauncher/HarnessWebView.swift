import AppKit
import SwiftUI
import WebKit

struct HarnessWebView: NSViewRepresentable {
    let url: URL
    let showsLauncherControl: Bool
    let onOpenLauncher: () -> Void

    private static let bridgeName = "harnessLauncher"

    func makeCoordinator() -> Coordinator {
        Coordinator(
            showsLauncherControl: showsLauncherControl,
            onOpenLauncher: onOpenLauncher
        )
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.userContentController.addUserScript(
            WKUserScript(
                source: Self.launcherControlScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
        )
        configuration.userContentController.add(context.coordinator, name: Self.bridgeName)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.onOpenLauncher = onOpenLauncher
        context.coordinator.showsLauncherControl = showsLauncherControl
        let visible = showsLauncherControl ? "true" : "false"
        webView.evaluateJavaScript(
            "window.__harnessLauncherSetControlVisible?.(\(visible)); window.__harnessLauncherControlWanted = \(visible);"
        )
        guard context.coordinator.loadedURL != url else { return }
        context.coordinator.loadedURL = url
        webView.load(URLRequest(url: url))
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        nsView.configuration.userContentController.removeScriptMessageHandler(forName: Self.bridgeName)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var loadedURL: URL?
        var showsLauncherControl: Bool
        var onOpenLauncher: () -> Void

        init(
            showsLauncherControl: Bool,
            onOpenLauncher: @escaping () -> Void
        ) {
            self.showsLauncherControl = showsLauncherControl
            self.onOpenLauncher = onOpenLauncher
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let visible = showsLauncherControl ? "true" : "false"
            webView.evaluateJavaScript(
                "window.__harnessLauncherControlWanted = \(visible); window.__harnessLauncherSetControlVisible?.(\(visible));"
            )
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == HarnessWebView.bridgeName,
                  message.body as? String == "open" else { return }
            onOpenLauncher()
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let destination = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }

            if destination.host == "127.0.0.1" || destination.host == "localhost" || navigationAction.targetFrame?.isMainFrame == false {
                decisionHandler(.allow)
            } else {
                NSWorkspace.shared.open(destination)
                decisionHandler(.cancel)
            }
        }
    }

    private static let launcherControlScript = #"""
    (() => {
      if (window.__harnessLauncherControlInstalled) return;
      window.__harnessLauncherControlInstalled = true;

      const controlId = 'harness-launcher-sidebar-control';
      const styleId = 'harness-launcher-sidebar-control-style';
      let wanted = window.__harnessLauncherControlWanted !== false;

      const localizedCopy = (settingsButton) => {
        const settingsText = settingsButton?.textContent?.trim() ?? '';
        const english = settingsText === 'Settings' || document.documentElement.lang.startsWith('en');
        return english
          ? { label: 'Launcher', title: 'Open launcher settings' }
          : { label: '启动器', title: '打开启动器设置' };
      };

      const settingsButton = () => {
        const foot = document.querySelector('[class*="footArea"]');
        return foot?.querySelector('button[aria-haspopup="dialog"]')
          ?? Array.from(document.querySelectorAll('button[aria-haspopup="dialog"]')).at(-1)
          ?? null;
      };

      const update = () => {
        const control = document.getElementById(controlId);
        if (!(control instanceof HTMLButtonElement)) return;
        const settings = settingsButton();
        const sidebarRoot = settings?.closest('[class*="root"]');
        if (sidebarRoot instanceof HTMLElement) {
          sidebarRoot.dataset.harnessLauncherSidebarRoot = 'true';
        }
        const wide = (settings?.textContent?.trim().length ?? 0) > 0;
        const copy = localizedCopy(settings);
        control.hidden = !wanted;
        control.dataset.wide = wide ? 'true' : 'false';
        control.setAttribute('aria-label', copy.title);
        control.title = copy.title;
        const label = control.querySelector('[data-launcher-label]');
        if (label instanceof HTMLElement) {
          if (label.textContent !== copy.label) label.textContent = copy.label;
          if (label.hidden !== !wide) label.hidden = !wide;
        }
      };

      const install = () => {
        const settings = settingsButton();
        const foot = settings?.closest('[class*="footArea"]');
        const footerActions = foot?.querySelector('[class*="footerActions"]');
        const controlSeat = footerActions ?? settings?.parentElement;
        if (!(settings instanceof HTMLButtonElement) || !(controlSeat instanceof HTMLElement)) return;

        const existingControl = document.getElementById(controlId);
        if (existingControl instanceof HTMLButtonElement) {
          if (existingControl.parentElement !== controlSeat) controlSeat.appendChild(existingControl);
          return;
        }

        if (document.getElementById(styleId) === null) {
          const style = document.createElement('style');
          style.id = styleId;
          style.textContent = `
            #${controlId} {
              flex: none;
              display: flex;
              align-items: center;
              gap: 8px;
              width: calc(100% + 8px);
              height: 34px;
              margin: 4px -4px 0;
              padding: 6px 2px 6px 10px;
              box-sizing: border-box;
              border: none;
              border-radius: 12px;
              background: transparent;
              cursor: pointer;
              overflow: hidden;
              color: var(--dsw-alias-label-primary);
              font-family: inherit;
              font-size: 14px;
              line-height: 22px;
              text-align: left;
            }
            #${controlId}:hover {
              background: var(--dsw-alias-interactive-bg-hover);
            }
            #${controlId}[data-wide="false"] {
              width: 36px;
              height: 36px;
              margin: 8px 0 0;
              padding: 0;
              justify-content: center;
              gap: 0;
              border-radius: 50%;
            }
            #${controlId}[hidden] { display: none !important; }
            #${controlId} svg { flex: none; }
            #${controlId} [data-launcher-label] {
              overflow: hidden;
              white-space: nowrap;
            }
            [data-harness-launcher-sidebar-root="true"] {
              padding-top: 50px !important;
            }
            [data-harness-launcher-sidebar-root="true"][class*="collapsed"] {
              padding-top: 62px !important;
            }
          `;
          document.head.appendChild(style);
        }

        const control = document.createElement('button');
        control.id = controlId;
        control.type = 'button';
        control.innerHTML = `
          <svg width="16" height="16" viewBox="0 0 16 16" fill="none" aria-hidden="true">
            <rect x="1.75" y="2.25" width="12.5" height="11.5" rx="2.25" stroke="currentColor" stroke-width="1.5"/>
            <path d="M5.25 2.5V13.5" stroke="currentColor" stroke-width="1.5"/>
            <circle cx="3.5" cy="5" r="0.75" fill="currentColor"/>
          </svg>
          <span data-launcher-label></span>
        `;
        control.addEventListener('click', () => {
          window.webkit?.messageHandlers?.harnessLauncher?.postMessage('open');
        });
        controlSeat.appendChild(control);
        update();
      };

      window.__harnessLauncherSetControlVisible = (visible) => {
        wanted = Boolean(visible);
        window.__harnessLauncherControlWanted = wanted;
        install();
        update();
      };

      const observer = new MutationObserver(() => { install(); update(); });
      window.setTimeout(() => {
        install();
        update();
        observer.observe(document.documentElement, {
          childList: true,
          subtree: true,
          attributes: true,
          attributeFilter: ['class', 'lang'],
        });
      }, 1200);
    })();
    """#
}
