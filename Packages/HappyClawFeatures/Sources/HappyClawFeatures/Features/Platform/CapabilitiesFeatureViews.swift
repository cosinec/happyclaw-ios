import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens
import HappyClawKit

struct SkillsFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if store.skills.isEmpty {
                    HCEmptyStateView(icon: "wand.and.stars", title: "暂无已安装技能", subtitle: "在 HappyClaw 服务端安装或同步 Skills 后即可在这里启停管理。")
                } else {
                    ForEach(store.skills) { skill in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(skill.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.textPrimary)
                                    if let source = skill.source {
                                        HCStatusBadge(source, tone: .neutral)
                                    }
                                }
                                if let desc = skill.description {
                                    Text(desc)
                                        .font(.caption)
                                        .foregroundStyle(palette.textMuted)
                                        .lineLimit(2)
                                }
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { skill.enabled },
                                set: { _ in Task { await store.toggleSkill(skill) } }
                            ))
                            .labelsHidden()
                            .tint(palette.accent)
                        }
                        .padding(14)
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
        .navigationTitle("Skills 技能库")
        .refreshable { await store.refreshPlatformOverview() }
    }
}

struct McpServersFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if store.mcpServers.isEmpty {
                    HCEmptyStateView(icon: "puzzlepiece.extension", title: "暂无 MCP 服务器", subtitle: "连接外部 MCP 服务以扩展文件、日历、知识库或智能家居工具。")
                } else {
                    ForEach(store.mcpServers) { server in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(server.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                HStack(spacing: 6) {
                                    HCStatusBadge(server.transport ?? "stdio", tone: .neutral)
                                    if let tools = server.toolCount {
                                        HCStatusBadge("\(tools) 个工具", tone: .accent)
                                    }
                                    HCStatusBadge(
                                        server.enabled ? (server.status ?? "connected") : "已停用",
                                        tone: server.enabled ? .success : .neutral,
                                        showDot: true
                                    )
                                }
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { server.enabled },
                                set: { _ in Task { await store.toggleMcpServer(server) } }
                            ))
                            .labelsHidden()
                            .tint(palette.accent)
                        }
                        .padding(14)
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
        .navigationTitle("MCP 服务器")
        .refreshable { await store.refreshPlatformOverview() }
    }
}

struct PluginsFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if store.plugins.isEmpty {
                    HCEmptyStateView(icon: "shippingbox", title: "暂无已安装插件", subtitle: "从 HappyClaw 插件市场安装扩展包后会显示在这里。")
                } else {
                    ForEach(store.plugins) { plugin in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(plugin.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                Spacer()
                                HCStatusBadge(plugin.enabled ? "已启用" : "已禁用", tone: plugin.enabled ? .success : .neutral)
                            }
                            if let market = plugin.marketplace {
                                Text(market)
                                    .font(.caption2)
                                    .foregroundStyle(palette.accent)
                            }
                            if let desc = plugin.description {
                                Text(desc)
                                    .font(.caption)
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                        .padding(14)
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
        .navigationTitle("插件市场")
        .refreshable { await store.refreshPlatformOverview() }
    }
}

struct ChannelsFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if store.channelAccounts.isEmpty {
                    HCEmptyStateView(icon: "antenna.radiowaves.left.and.right", title: "暂无 IM 渠道账号", subtitle: "在 HappyClaw 绑定飞书、Telegram、Discord、微信或 QQ 机器人即可实现多端协同。")
                } else {
                    ForEach(store.channelAccounts) { ch in
                        HStack(spacing: 12) {
                            Image(systemName: icon(for: ch.provider))
                                .font(.title3)
                                .foregroundStyle(palette.accent)
                                .frame(width: 40, height: 40)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.accentSoft))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(ch.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                Text(ch.pairedCount > 0
                                    ? "\(ch.provider.uppercased()) · 已挂载 \(ch.pairedCount) 个群/会话"
                                    : "\(ch.provider.uppercased()) · 状态 \(ch.status)")
                                    .font(.caption)
                                    .foregroundStyle(palette.textMuted)
                            }
                            Spacer()
                            HCStatusBadge(
                                ch.enabled ? "在线" : "未启用",
                                tone: ch.enabled ? .success : .neutral,
                                showDot: true
                            )
                        }
                        .padding(14)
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
        .navigationTitle("IM 渠道挂载")
        .refreshable { await store.refreshPlatformOverview() }
    }

    private func icon(for provider: String) -> String {
        switch provider.lowercased() {
        case "feishu": return "paperplane.fill"
        case "telegram": return "location.north.fill"
        case "discord": return "headphones"
        default: return "message.fill"
        }
    }
}
