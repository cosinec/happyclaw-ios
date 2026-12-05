import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens

/// Central Platform Hub driven directly by `FeatureRegistry`.
/// Any new Web module registered in `FeatureRegistry` automatically surfaces here.
struct PlatformHubView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    private let hubCategories: [FeatureCategory] = [
        .knowledgeAndTasks,
        .capabilities,
        .observability,
        .personalization,
    ]

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack(path: $bindableStore.platformPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // User & Server Identity Card
                    HStack(spacing: 12) {
                        HCBrandMark(size: 46)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.currentUser?.displayName ?? store.currentUser?.username ?? "HappyClaw")
                                .font(.headline)
                                .foregroundStyle(palette.textPrimary)
                            Text(store.isDemoMode ? "交互式全功能 Demo 环境" : store.serverURLString)
                                .font(.caption)
                                .foregroundStyle(palette.textMuted)
                                .lineLimit(1)
                        }
                        Spacer()
                        HCStatusBadge(
                            store.monitorStatus?.healthy == false ? "需关注" : "健康",
                            tone: store.monitorStatus?.healthy == false ? .warning : .success,
                            showDot: true
                        )
                    }
                    .padding(14)
                    .hcPaperCard()

                    // Dynamic Feature Groups from FeatureRegistry
                    ForEach(hubCategories, id: \.self) { category in
                        let items = FeatureRegistry.features(in: category)
                        VStack(alignment: .leading, spacing: 8) {
                            HCSectionHeader(category.rawValue, trailing: "\(items.count) 项能力")
                            VStack(spacing: 0) {
                                ForEach(items) { descriptor in
                                    if let dest = descriptor.platformDestination {
                                        NavigationLink(value: dest) {
                                            PlatformFeatureRow(descriptor: descriptor, badgeText: badgeCount(for: dest))
                                        }
                                        .buttonStyle(.plain)
                                        if descriptor.id != items.last?.id {
                                            Divider().padding(.leading, 54)
                                        }
                                    }
                                }
                            }
                            .hcPaperCard()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
                .frame(maxWidth: 860)
                .frame(maxWidth: .infinity)
            }
            .background(palette.canvas.ignoresSafeArea())
            .navigationTitle("平台中心")
            .navigationDestination(for: PlatformDestination.self) { destination in
                destinationView(for: destination)
            }
            .refreshable {
                await store.refreshPlatformOverview()
            }
        }
    }

    private func badgeCount(for destination: PlatformDestination) -> String? {
        switch destination {
        case .memory: return "\(store.memoryItems.count)"
        case .workItems: return "\(store.workItems.count)"
        case .skills: return "\(store.skills.filter(\.enabled).count)/\(store.skills.count)"
        case .mcpServers: return "\(store.mcpServers.filter(\.enabled).count)"
        case .plugins: return "\(store.plugins.count)"
        case .channels: return "\(store.channelAccounts.filter(\.enabled).count)"
        case .appearance: return store.appearance.colorScheme.displayName
        case .webParityRegistry: return "\(FeatureRegistry.allFeatures.count) 项"
        default: return nil
        }
    }

    @ViewBuilder
    private func destinationView(for destination: PlatformDestination) -> some View {
        switch destination {
        case .memory:
            MemoryFeatureView()
        case .workItems:
            WorkItemsStandaloneView()
        case .skills:
            SkillsFeatureView()
        case .mcpServers:
            McpServersFeatureView()
        case .plugins:
            PluginsFeatureView()
        case .channels:
            ChannelsFeatureView()
        case .usage:
            UsageBillingFeatureView()
        case .monitor:
            MonitorFeatureView()
        case .appearance:
            AppearanceSettingsView()
        case .settings:
            AccountSettingsView()
        case .webParityRegistry:
            WebParityRegistryView()
        }
    }
}

private struct PlatformFeatureRow: View {
    @Environment(\.hcPalette) private var palette
    let descriptor: WebFeatureDescriptor
    let badgeText: String?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: descriptor.systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(palette.accent)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.accentSoft))

            VStack(alignment: .leading, spacing: 2) {
                Text(descriptor.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Text(descriptor.subtitle)
                    .font(.caption)
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            if let badgeText {
                Text(badgeText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
            }
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(palette.textMuted)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}
