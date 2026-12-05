import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens
import HappyClawKit

/// Top-level root view of the HappyClaw iOS 26 Liquid Glass app.
public struct HappyClawRootView: View {
    @State private var store: AppStore

    @MainActor
    public init(store: AppStore? = nil) {
        _store = State(initialValue: store ?? AppStore())
    }

    public var body: some View {
        HappyClawThemeContainer(preferences: store.appearance) {
            RootContentContainer()
                .environment(store)
        }
    }
}

private struct RootContentContainer: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        ZStack(alignment: .top) {
            palette.canvas.ignoresSafeArea()

            Group {
                switch store.connectionState {
                case .signedOut:
                    ServerLoginView()
                case .authenticating:
                    VStack(spacing: 14) {
                        HCBrandMark(size: 56)
                        ProgressView()
                            .tint(palette.accent)
                        Text("正在连接 HappyClaw…")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                case .connected:
                    MainShellView()
                }
            }

            if let toast = store.platformToast {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(palette.accent)
                    Text(toast)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(palette.textPrimary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .hcLiquidGlass(in: Capsule(), interactive: false)
                .padding(.top, 12)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(100)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: store.platformToast)
    }
}

/// Native adaptive TabView shell.
/// Lets iOS 26 / iOS 27.1 natively render Liquid Glass bottom tabs on compact iPhone,
/// relocate to a vertical side bar on outer landscape displays (e.g. iPhone Duo 5.4"),
/// and adapt to top/sidebar navigation on unfolded regular-width displays (e.g. iPhone Duo 7.6" / iPad).
private struct MainShellView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        @Bindable var bindableStore = store

        TabView(selection: $bindableStore.selectedTab) {
            Tab(AppTab.chat.title, systemImage: AppTab.chat.systemImage, value: AppTab.chat) {
                ChatWorkbenchView()
            }
            Tab(AppTab.workspaces.title, systemImage: AppTab.workspaces.systemImage, value: AppTab.workspaces) {
                WorkspacesFeatureView()
            }
            Tab(AppTab.agents.title, systemImage: AppTab.agents.systemImage, value: AppTab.agents) {
                AgentsFeatureView()
            }
            Tab(AppTab.automations.title, systemImage: AppTab.automations.systemImage, value: AppTab.automations) {
                AutomationsFeatureView()
            }
            Tab(AppTab.platform.title, systemImage: AppTab.platform.systemImage, value: AppTab.platform) {
                PlatformHubView()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(palette.accent)
    }
}

/// Native NavigationSplitView + trailing Inspector workbench for the Chat tab.
/// Automatically adapts between single-column compact navigation (folded iPhone Duo 5.4" / iPhone)
/// and side-by-side split view + trailing inspector column (unfolded iPhone Duo 7.6" / iPad).
private struct ChatWorkbenchView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    @State private var splitVisibility: NavigationSplitViewVisibility = .automatic
    @State private var preferredCompactColumn: NavigationSplitViewColumn = .detail
    @State private var didApplyLaunchArgs = false

    var body: some View {
        @Bindable var bindableStore = store

        NavigationSplitView(
            columnVisibility: $splitVisibility,
            preferredCompactColumn: $preferredCompactColumn
        ) {
            WorkspaceSessionSidebarView(preferredCompactColumn: $preferredCompactColumn)
        } detail: {
            ChatFeatureView()
        }
        .navigationSplitViewStyle(.balanced)
        .inspector(isPresented: $bindableStore.inspectorPresented) {
            SessionInspectorView()
                .inspectorColumnWidth(min: 260, ideal: 300, max: 360)
        }
        #if os(iOS)
        .onChange(of: horizontalSizeClass) { _, newSizeClass in
            // Auto-collapse inspector when folding from unfolded regular width to compact outer display.
            if newSizeClass == .compact && store.inspectorPresented {
                store.inspectorPresented = false
            }
        }
        #endif
        .task {
            guard !didApplyLaunchArgs else { return }
            didApplyLaunchArgs = true
            let args = ProcessInfo.processInfo.arguments
            if args.contains("--open-chat") {
                preferredCompactColumn = .detail
            }
            if args.contains("--open-inspector") {
                store.inspectorPresented = true
            }
        }
    }
}

/// Native sidebar listing Workspaces and Sessions inside `ChatWorkbenchView`'s `NavigationSplitView`.
private struct WorkspaceSessionSidebarView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    @Binding var preferredCompactColumn: NavigationSplitViewColumn

    var body: some View {
        List {
            ForEach(store.workspaces) { workspace in
                Section {
                    let sessions = store.sessionsByWorkspace[workspace.jid] ?? []
                    ForEach(sessions) { session in
                        let isSelected = store.selectedWorkspaceJid == workspace.jid
                            && store.selectedSessionId == session.id
                        Button {
                            preferredCompactColumn = .detail
                            Task {
                                await store.selectSession(
                                    workspaceJid: workspace.jid,
                                    sessionId: session.id,
                                    switchToChat: false
                                )
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: session.isPinned ? "pin.fill" : "bubble.left")
                                    .font(.caption)
                                    .foregroundStyle(isSelected ? palette.accent : palette.textMuted)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(session.name)
                                        .font(.subheadline.weight(isSelected ? .semibold : .regular))
                                        .foregroundStyle(palette.textPrimary)
                                        .lineLimit(1)
                                    if let preview = session.lastMessagePreview, !preview.isEmpty {
                                        Text(preview)
                                            .font(.caption2)
                                            .foregroundStyle(palette.textMuted)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 4)
                                if session.isRunning {
                                    Circle()
                                        .fill(palette.success)
                                        .frame(width: 7, height: 7)
                                } else if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(palette.accent)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(
                            isSelected
                                ? palette.accentSoft.opacity(0.7)
                                : Color.clear
                        )
                    }
                } header: {
                    HStack(spacing: 6) {
                        if let emoji = workspace.agentProfileAvatarEmoji, !emoji.isEmpty {
                            Text(emoji)
                        } else {
                            HCBrandMark(size: 16)
                        }
                        Text(workspace.name)
                            .lineLimit(1)
                        Spacer()
                        Button {
                            preferredCompactColumn = .detail
                            Task { await store.createSession(in: workspace.jid) }
                        } label: {
                            Image(systemName: "plus")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(palette.accent)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("在 \(workspace.name) 新建会话")
                    }
                }
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        #endif
        .scrollContentBackground(.hidden)
        .background(palette.canvas.ignoresSafeArea())
        .navigationTitle("对话")
        .refreshable {
            await store.refreshWorkspaces()
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    if let wsJid = store.selectedWorkspaceJid {
                        preferredCompactColumn = .detail
                        Task { await store.createSession(in: wsJid) }
                    }
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("新建会话")
            }
        }
    }
}
