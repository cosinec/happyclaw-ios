import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens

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

private struct MainShellView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        @Bindable var bindableStore = store

        ZStack(alignment: .bottom) {
            Group {
                switch store.selectedTab {
                case .chat:
                    ChatFeatureView()
                case .workspaces:
                    WorkspacesFeatureView()
                case .agents:
                    AgentsFeatureView()
                case .automations:
                    AutomationsFeatureView()
                case .platform:
                    PlatformHubView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            FloatingGlassTabBar(selectedTab: $bindableStore.selectedTab)
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
        }
        .sheet(isPresented: $bindableStore.inspectorPresented) {
            SessionInspectorSheet()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

/// Apple iOS 26 floating Liquid Glass tab bar with matched-geometry active capsule.
struct FloatingGlassTabBar: View {
    @Environment(\.hcPalette) private var palette
    @Binding var selectedTab: AppTab
    @Namespace private var activeTabNS

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 16, weight: isSelected ? .semibold : .regular))
                        Text(tab.title)
                            .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? palette.accent : palette.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(palette.accentSoft)
                                .matchedGeometryEffect(id: "active-tab-pill", in: activeTabNS)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .hcLiquidGlass(in: Capsule(), interactive: true)
    }
}
