import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens
import HappyClawKit

struct WorkspacesFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    @State private var showCreateWorkspace = false
    @State private var newName = ""
    @State private var newFolder = ""
    @State private var newMode = "host"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Header Summary
                    HStack(spacing: 12) {
                        HCMetricTile(
                            title: "工作区",
                            value: "\(store.workspaces.count)",
                            subtitle: "独立文件与记忆隔离",
                            icon: "square.stack.3d.up"
                        )
                        HCMetricTile(
                            title: "活跃会话",
                            value: "\(totalSessionCount)",
                            subtitle: store.wsConnected ? "实时通道已连接" : "等待重连",
                            icon: "bubble.left.and.bubble.right"
                        )
                    }

                    ForEach(store.workspaces) { workspace in
                        WorkspaceCard(workspace: workspace)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
                .frame(maxWidth: 860)
                .frame(maxWidth: .infinity)
            }
            .background(palette.canvas.ignoresSafeArea())
            .navigationTitle("工作区")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showCreateWorkspace = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(palette.accent)
                    }
                    .accessibilityLabel("新建工作区")
                }
            }
            .refreshable {
                await store.refreshWorkspaces()
            }
            .sheet(isPresented: $showCreateWorkspace) {
                NavigationStack {
                    Form {
                        Section("基本信息") {
                            TextField("工作区名称（如：产品研发）", text: $newName)
                            TextField("目录标识（可选，留空自动生成）", text: $newFolder)
                                #if os(iOS)
                                .textInputAutocapitalization(.never)
                                #endif
                                .autocorrectionDisabled()
                        }
                        Section("运行模式") {
                            Picker("执行环境", selection: $newMode) {
                                Text("Host 宿主机").tag("host")
                                Text("Container 隔离容器").tag("container")
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    .navigationTitle("新建工作区")
                    #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                    #endif
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("取消") { showCreateWorkspace = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("创建") {
                                let name = newName
                                let folder = newFolder
                                let mode = newMode
                                showCreateWorkspace = false
                                newName = ""
                                newFolder = ""
                                Task { await store.createWorkspace(name: name, folder: folder, executionMode: mode) }
                            }
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }

    private var totalSessionCount: Int {
        store.sessionsByWorkspace.values.reduce(0) { $0 + $1.count }
    }
}

private struct WorkspaceCard: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    let workspace: WorkspaceGroup

    private var sessions: [SessionInfo] {
        store.sessionsByWorkspace[workspace.jid] ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if let emoji = workspace.agentProfileAvatarEmoji, !emoji.isEmpty {
                    Text(emoji)
                        .font(.title3)
                        .frame(width: 38, height: 38)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(palette.accentSoft))
                } else {
                    HCBrandMark(size: 38)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(workspace.name)
                            .font(.headline)
                            .foregroundStyle(palette.textPrimary)
                        if workspace.isMyHome == true {
                            HCStatusBadge("Home", tone: .accent)
                        }
                    }
                    Text("\(workspace.agentProfileName ?? "HappyClaw") · \(workspace.folder)")
                        .font(.caption)
                        .foregroundStyle(palette.textMuted)
                }

                Spacer()

                HCStatusBadge(
                    (workspace.executionMode ?? "host") == "container" ? "Container" : "Host",
                    tone: (workspace.executionMode ?? "host") == "container" ? .warning : .neutral
                )
            }

            Divider()

            VStack(spacing: 8) {
                ForEach(sessions) { session in
                    let isSelected = store.selectedWorkspaceJid == workspace.jid && store.selectedSessionId == session.id
                    Button {
                        Task { await store.selectSession(workspaceJid: workspace.jid, sessionId: session.id, switchToChat: true) }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: session.isPinned ? "pin.fill" : "bubble.left")
                                .font(.caption)
                                .foregroundStyle(isSelected ? palette.accent : palette.textMuted)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(session.name)
                                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                                if let preview = session.lastMessagePreview {
                                    Text(preview)
                                        .font(.caption2)
                                        .foregroundStyle(palette.textMuted)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            if session.isRunning {
                                HCStatusBadge("运行中", tone: .success, showDot: true)
                            } else if isSelected {
                                HCStatusBadge("当前", tone: .accent)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelected ? palette.accentSoft : palette.surface)
                        )
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            Task { await store.deleteSession(workspaceJid: workspace.jid, sessionId: session.id) }
                        } label: {
                            Label("删除会话", systemImage: "trash")
                        }
                    }
                }

                Button {
                    Task { await store.createSession(in: workspace.jid) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                        Text("在此工作区新建会话")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(palette.accent.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .hcPaperCard()
        .contextMenu {
            Button {
                Task { await store.createSession(in: workspace.jid) }
            } label: {
                Label("新建会话", systemImage: "square.and.pencil")
            }
            if workspace.isMyHome != true && workspace.isHome != true {
                Button(role: .destructive) {
                    Task { await store.deleteWorkspace(jid: workspace.jid) }
                } label: {
                    Label("删除工作区", systemImage: "trash")
                }
            }
        }
    }
}
