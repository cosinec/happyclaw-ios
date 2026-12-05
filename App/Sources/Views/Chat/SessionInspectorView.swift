import HappyClawKit
import SwiftUI

/// Trailing Inspector column (designed for iPhone Duo 7.6" unfolded display and iPad,
/// presented as a sheet on compact screens).
struct SessionInspectorView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        NavigationStack {
            List {
                if let workspace = store.selectedWorkspace, let session = store.selectedSession {
                    Section("会话状态") {
                        LabeledContent("工作区", value: workspace.name)
                        LabeledContent("执行模式", value: workspace.executionMode == "host" ? "Host 宿主机" : "Container 容器")
                        LabeledContent("工作方式", value: workspace.workMode == "multi" ? "多任务" : "单任务")
                        LabeledContent("模型", value: store.activeModelSummary.model)
                        if let effort = store.activeModelSummary.effort {
                            LabeledContent("推理档位", value: effort)
                        }
                        LabeledContent("状态", value: session.isRunning ? "运行中" : "空闲")
                    }
                }

                if let usage = store.activeContextUsage, let pct = usage.percentage {
                    Section("上下文窗口") {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("已使用")
                                    .font(.subheadline)
                                Spacer()
                                Text("\(Int(pct.rounded()))%")
                                    .font(.subheadline.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(store.accentTheme.color)
                            }
                            ProgressView(value: min(max(pct / 100.0, 0), 1))
                                .tint(store.accentTheme.color)
                            if let used = usage.usedTokens, let window = usage.contextWindow {
                                Text("\(used.formatted()) / \(window.formatted()) tokens")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("工作区文件") {
                    if store.activeFiles.isEmpty {
                        Text("暂无文件列表")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.activeFiles) { entry in
                            HStack(spacing: 10) {
                                Image(systemName: entry.isDirectory ? "folder.fill" : "doc.text")
                                    .foregroundStyle(entry.isDirectory ? store.accentTheme.color : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.name)
                                        .font(.subheadline)
                                        .lineLimit(1)
                                    if let size = entry.size {
                                        Text(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("检查器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        store.inspectorPresented = false
                    }
                }
            }
        }
    }
}
