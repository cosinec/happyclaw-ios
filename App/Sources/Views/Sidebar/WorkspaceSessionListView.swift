import HappyClawKit
import SwiftUI

struct SessionSelectionKey: Hashable, Sendable {
    let workspaceJid: String
    let sessionId: String
}

struct WorkspaceSessionListView: View {
    @Environment(AppStore.self) private var store
    @Binding var selection: SessionSelectionKey?

    var body: some View {
        List(selection: $selection) {
            if store.isDemoMode {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .foregroundStyle(store.accentTheme.color)
                        Text("本地演示模式 · 原生 Liquid Glass & iPhone Duo")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            ForEach(store.workspaces) { workspace in
                Section {
                    if store.expandedWorkspaces.contains(workspace.jid) {
                        let sessions = store.sessionsByWorkspace[workspace.jid] ?? []
                        if sessions.isEmpty {
                            Button {
                                Task { await store.createSession(in: workspace.jid) }
                            } label: {
                                Label("新建首个会话", systemImage: "plus.circle")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            ForEach(sessions) { session in
                                let key = SessionSelectionKey(workspaceJid: workspace.jid, sessionId: session.id)
                                NavigationLink(value: key) {
                                    sessionRowContent(session: session)
                                }
                                .tag(key)
                            }
                        }
                    }
                } header: {
                    workspaceHeader(workspace)
                }
            }
        }
        .listStyle(.sidebar)
        .refreshable {
            await store.refreshWorkspaces()
        }
    }

    private func workspaceHeader(_ workspace: WorkspaceGroup) -> some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(.snappy) {
                    if store.expandedWorkspaces.contains(workspace.jid) {
                        store.expandedWorkspaces.remove(workspace.jid)
                    } else {
                        store.expandedWorkspaces.insert(workspace.jid)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: store.expandedWorkspaces.contains(workspace.jid) ? "chevron.down" : "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                    Text(workspace.agentProfileAvatarEmoji ?? (workspace.isMyHome == true ? "🏠" : "📁"))
                    Text(workspace.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if workspace.workMode == "multi" {
                        Text("多任务")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(store.accentTheme.color.opacity(0.14)))
                            .foregroundStyle(store.accentTheme.color)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                Task { await store.createSession(in: workspace.jid) }
            } label: {
                Image(systemName: "plus")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("在 \(workspace.name) 新建会话")
        }
        .textCase(nil)
    }

    private func sessionRowContent(session: SessionInfo) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(session.isRunning ? store.accentTheme.color : Color.secondary.opacity(0.28))
                .frame(width: 8, height: 8)
                .padding(.top, 6)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    if session.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(store.accentTheme.color)
                    }
                    Text(session.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                if let preview = session.lastMessagePreview, !preview.isEmpty {
                    Text(preview)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
