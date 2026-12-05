import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens
import HappyClawKit

struct AgentsFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    @State private var selectedProfile: AgentProfile?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if store.agentProfiles.isEmpty {
                        HCEmptyStateView(
                            icon: "sparkles",
                            title: "暂无自定义智能体",
                            subtitle: "你可以在 HappyClaw 对话中通过 Agent Builder 创建具备独立 IDENTITY / SOUL / AGENTS / TOOLS 的专属智能体。"
                        )
                    } else {
                        ForEach(store.agentProfiles) { profile in
                            Button {
                                selectedProfile = profile
                            } label: {
                                AgentProfileCard(profile: profile)
                            }
                            .buttonStyle(.plain)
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
            .navigationTitle("智能体")
            .refreshable {
                await store.refreshPlatformOverview()
            }
            .sheet(item: $selectedProfile) { profile in
                AgentProfileDetailSheet(profile: profile)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }
}

private struct AgentProfileCard: View {
    @Environment(\.hcPalette) private var palette
    let profile: AgentProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                if profile.isBuiltIn || (profile.avatarEmoji?.isEmpty ?? true) {
                    HCBrandMark(size: 46)
                } else {
                    Text(profile.avatarEmoji!)
                        .font(.title2)
                        .frame(width: 46, height: 46)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.accentSoft))
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(profile.name)
                            .font(.headline)
                            .foregroundStyle(palette.textPrimary)
                        if profile.isBuiltIn {
                            HCStatusBadge("内置主控", tone: .accent)
                        }
                    }
                    Text(profile.modelSummary ?? "默认模型策略")
                        .font(.caption)
                        .foregroundStyle(palette.textMuted)
                }

                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textMuted)
            }

            if let identity = profile.identityPrompt, !identity.isEmpty {
                Text(identity)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
            }

            HStack(spacing: 6) {
                HCStatusBadge("\(profile.workspaceCount) 个工作区", tone: .neutral)
                ForEach(profile.tags.prefix(3), id: \.self) { tag in
                    HCStatusBadge(tag, tone: .neutral)
                }
            }
        }
        .padding(14)
        .hcPaperCard()
    }
}

private struct AgentProfileDetailSheet: View {
    @Environment(\.hcPalette) private var palette
    @Environment(\.dismiss) private var dismiss
    let profile: AgentProfile

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        if profile.isBuiltIn || (profile.avatarEmoji?.isEmpty ?? true) {
                            HCBrandMark(size: 60)
                        } else {
                            Text(profile.avatarEmoji!)
                                .font(.largeTitle)
                                .frame(width: 60, height: 60)
                                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(palette.accentSoft))
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(profile.name)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(palette.textPrimary)
                            Text(profile.modelSummary ?? "继承工作区模型策略")
                                .font(.caption)
                                .foregroundStyle(palette.textMuted)
                        }
                    }

                    promptBlock(title: "IDENTITY · 身份与职责", content: profile.identityPrompt)
                    promptBlock(title: "SOUL · 原则与沟通风格", content: profile.soulPrompt)
                    promptBlock(title: "AGENTS · 执行工作流", content: profile.agentsPrompt)
                    promptBlock(title: "TOOLS · 能力与工具策略", content: profile.toolsPrompt)
                }
                .padding(16)
            }
            .background(palette.canvas.ignoresSafeArea())
            .navigationTitle("四段结构化定义")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func promptBlock(title: String, content: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HCSectionHeader(title)
            Text((content?.isEmpty == false) ? content! : "（未单独配置，继承默认规则）")
                .font(.subheadline)
                .foregroundStyle((content?.isEmpty == false) ? palette.textPrimary : palette.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .hcPaperCard(cornerRadius: 14)
        }
    }
}
