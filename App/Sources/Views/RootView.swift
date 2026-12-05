import HappyClawKit
import SwiftUI

/// Adaptive shell built from first principles for both standard iPhones and iPhone Duo:
/// - Compact width (standard iPhone & iPhone Duo 5.4" outer display): NavigationStack drill-down
///   with concise toolbar actions so iOS 27.1 vertical side bars stay uncluttered.
/// - Regular width (iPhone Duo 7.6" unfolded inner display & iPad): NavigationSplitView + trailing
///   Inspector panel for files, context ring, and run details without crossing the hinge axis.
struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var splitVisibility: NavigationSplitViewVisibility = .all
    @State private var preferredCompactColumn: NavigationSplitViewColumn = .sidebar

    private var selectionBinding: Binding<SessionSelectionKey?> {
        Binding(
            get: {
                guard let ws = store.selectedWorkspaceJid, let sid = store.selectedSessionId else {
                    return nil
                }
                return SessionSelectionKey(workspaceJid: ws, sessionId: sid)
            },
            set: { newValue in
                guard let newValue else { return }
                preferredCompactColumn = .detail
                Task {
                    await store.selectSession(
                        workspaceJid: newValue.workspaceJid,
                        sessionId: newValue.sessionId
                    )
                }
            }
        )
    }

    var body: some View {
        @Bindable var bindableStore = store

        Group {
            switch store.connectionState {
            case .signedOut, .authenticating:
                ServerLoginView()
            case .connected:
                connectedShell
            }
        }
        .sheet(isPresented: $bindableStore.showSettings) {
            SettingsSheetView()
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(28)
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--open-chat") {
                preferredCompactColumn = .detail
            }
            if ProcessInfo.processInfo.arguments.contains("--open-inspector") {
                store.inspectorPresented = true
            }
        }
    }

    @ViewBuilder
    private var connectedShell: some View {
        @Bindable var bindableStore = store

        NavigationSplitView(
            columnVisibility: $splitVisibility,
            preferredCompactColumn: $preferredCompactColumn
        ) {
            WorkspaceSessionListView(selection: selectionBinding)
                .navigationTitle("HappyClaw")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            if let wsJid = store.selectedWorkspaceJid ?? store.workspaces.first?.jid {
                                preferredCompactColumn = .detail
                                Task { await store.createSession(in: wsJid) }
                            }
                        } label: {
                            Image(systemName: "square.and.pencil")
                        }
                        .accessibilityLabel("新建会话")
                    }
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            store.showSettings = true
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                        }
                        .accessibilityLabel("设置")
                    }
                }
        } detail: {
            if store.selectedSession != nil {
                ChatView()
            } else {
                ContentUnavailableView(
                    "选择一个会话",
                    systemImage: "bubble.left.and.text.bubble.right",
                    description: Text("在左侧选择工作区会话，或点击右上角新建对话。")
                )
            }
        }
        .navigationSplitViewStyle(.balanced)
        .inspector(isPresented: $bindableStore.inspectorPresented) {
            SessionInspectorView()
                .inspectorColumnWidth(min: 260, ideal: 300, max: 360)
        }
        .onChange(of: horizontalSizeClass) { _, newValue in
            // Auto-collapse inspector when folding iPhone Duo back to its 5.4" outer screen.
            if newValue == .compact && store.inspectorPresented {
                store.inspectorPresented = false
            }
        }
    }
}
