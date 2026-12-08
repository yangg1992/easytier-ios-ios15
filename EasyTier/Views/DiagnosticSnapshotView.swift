import SwiftUI
import OSLog
import NetworkExtension
#if os(iOS)
import UIKit
#endif
import EasyTierShared

/// One-tap in-app diagnostics:
/// 1) live snapshot of the VPN profiles registered in the system,
/// 2) recent (10 min) logs of this process, including the in-process
///    NetworkExtension framework logs that explain why the tunnel refused
///    to start (which are otherwise only visible through Console.app).
struct DiagnosticSnapshotView: View {
    @State private var report: String = "点击下方按钮采集。"
    @State private var isCollecting = false
    @State private var shareURL: URL?

    var body: some View {
        Form {
            Section(header: Text("操作")) {
                Button {
                    collect()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "stethoscope")
                        Text("采集最近10分钟日志 + VPN状态")
                    }
                }
                .disabled(isCollecting)

                if isCollecting {
                    HStack {
                        ProgressView()
                        Text("采集中…")
                    }
                }

#if os(iOS)
                Button {
                    UIPasteboard.general.string = report
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "doc.on.doc")
                        Text("复制全部到剪贴板")
                    }
                }
#endif

                Button {
                    exportFile()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "square.and.arrow.up")
                        Text("导出为文本文件分享")
                    }
                }
            }

            Section(header: Text("诊断建议")) {
                Text("先在首页点一次「连接」，等状态变回「未连接」后 5 秒，再回到本页点采集，这样能抓到失败瞬间的系统框架日志。")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Section(header: Text("结果")) {
                ScrollView {
                    Text(report)
                        .font(.system(size: 10, design: .monospaced))
                        .textSelectionCompat
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .compatGroupedFormStyle()
        .navigationTitle("诊断 Diagnostics")
        .adaptiveNavigationBarTitleInline()
        .sheet(item: Binding(
            get: { shareURL.map { IdentifiableURL($0) } },
            set: { shareURL = $0?.url }
        )) { item in
            ShareSheet(activityItems: [item.url])
        }
    }

    private func collect() {
        isCollecting = true
        Task.detached(priority: .userInitiated) {
            var out: [String] = []
            let fmt = DateFormatter()
            fmt.dateFormat = "HH:mm:ss.SSS"
            let appBuild = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
            out.append("=== EasyTier 诊断报告 \(fmt.string(from: Date())) (build \(appBuild)) ===")
            out.append("")

            // --- VPN profile snapshot ---
            out.append("== 系统内 VPN 配置 ==")
            do {
                let managers = try await withTimeout(20, api: "loadAllFromPreferences(diag)") {
                    try await NETunnelProviderManager.loadAllFromPreferences()
                }
                if managers.isEmpty {
                    out.append("(无 VPN 配置)")
                }
                for m in managers {
                    out.append("- \(m.localizedDescription ?? "?") | enabled=\(m.isEnabled) status=\(m.connection.status.rawValue) onDemand=\(m.isOnDemandEnabled)")
                    if let tunnel = m.protocolConfiguration as? NETunnelProviderProtocol {
                        out.append("    provider=\(tunnel.providerBundleIdentifier ?? "nil") server=\(tunnel.serverAddress ?? "nil")")
                    }
                }
            } catch {
                out.append("读取失败: \(error)")
            }
            out.append("")

            // --- last tunnel error written by the provider extension ---
            out.append("== 隧道扩展最后错误 (TunnelLastError) ==")
            if let defaults = UserDefaults(suiteName: APP_GROUP_ID) {
                out.append(defaults.string(forKey: "TunnelLastError") ?? "(空,扩展从未写入过错误)")
            } else {
                out.append("(App Group 不可用)")
            }
            out.append("")

            // --- extension log file (written by the tunnel process) ---
            out.append("== 扩展日志 easytier.log(最后200行) ==")
            if let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: APP_GROUP_ID) {
                let logURL = container.appendingPathComponent(LOG_FILENAME)
                if let data = try? Data(contentsOf: logURL) {
                    let logText = String(decoding: data, as: UTF8.self)
                    let lines = logText.split(separator: "\n", omittingEmptySubsequences: false)
                    for l in lines.suffix(200) { out.append(String(l)) }
                    out.append("(共 \(lines.count) 行)")
                } else {
                    out.append("(文件不存在或不可读: \(logURL.lastPathComponent))")
                }
            } else {
                out.append("(App Group 容器不可用)")
            }
            out.append("")

            // --- in-process logs ---
            out.append("== 进程内日志(近10分钟,含 NetworkExtension 框架) ==")
            let cutoff = Date().addingTimeInterval(-600)
            var count = 0
            do {
                // APIs introduced in iOS 15 (ObjC: storeWithScope: / positionWithDate: /
                // entriesEnumeratorWithOptions:position:predicate:), so they exist on iOS 15.7
                // runtime even though the Xcode 27 Swift naming differs from the old
                // OSLogStore.shared()/position(from:offset:) overlay spelling.
                let store = try OSLogStore(scope: .currentProcessIdentifier)
                let position = store.position(date: cutoff)
                for entry in try store.getEntries(with: [], at: position, matching: nil) {
                    guard let log = entry as? OSLogEntryLog else { continue }
                    // A sandboxed app's store only contains this process's
                    // entries, which includes the in-process NetworkExtension
                    // framework logs.
                    let level: String
                    switch log.level {
                    case .error: level = "E"
                    case .fault: level = "F"
                    case .info: level = "I"
                    default: level = "D"
                    }
                    // composedMessage exists on the iOS 15.7 runtime but is gone
                    // from the Xcode 27 Swift interface; fetch it dynamically.
                    let message: String
                    if log.responds(to: Selector(("composedMessage"))),
                       let composed = log.value(forKey: "composedMessage") as? String {
                        message = composed
                    } else {
                        message = log.formatString
                    }
                    out.append("\(fmt.string(from: entry.date)) \(level) [\(log.subsystem)|\(log.category)] \(message)")
                    count += 1
                    if count >= 1500 { out.append("(截断于 1500 条)"); break }
                }
            } catch {
                out.append("OSLogStore 读取失败: \(error)")
            }
            out.append("(共 \(count) 条)")

            let text = out.joined(separator: "\n")
            await MainActor.run {
                report = text
                isCollecting = false
            }
        }
    }

    private func exportFile() {
        let name = "easytier-diag-\(Int(Date().timeIntervalSince1970)).txt"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? report.write(to: url, atomically: true, encoding: .utf8)
        shareURL = url
    }
}

private extension View {
    /// Text selection needs iOS 16; harmless no-op fallback.
    @ViewBuilder var textSelectionCompat: some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            self.textSelection(.enabled)
        } else {
            self
        }
    }
}
