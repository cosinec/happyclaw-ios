import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens
import HappyClawKit

struct AutomationsFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    @State private var segment: Int = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("视图", selection: $segment) {
                        Text("定时自动化 (\(store.automations.count))").tag(0)
                        Text("工作项队列 (\(store.workItems.count))").tag(1)
                    }
                    .pickerStyle(.segmented)

                    if segment == 0 {
                        if store.automations.isEmpty {
                            HCEmptyStateView(
                                icon: "bolt.badge.clock",
                                title: "暂无定时自动化",
                                subtitle: "在对话中说「每天早上 9 点帮我巡检 CI」即可通过 automation_create 自动创建。"
                            )
                        } else {
                            ForEach(store.automations) { item in
                                AutomationCard(item: item)
                            }
                        }
                    } else {
                        if store.workItems.isEmpty {
                            HCEmptyStateView(
                                icon: "checklist",
                                title: "暂无待处理工作项",
                                subtitle: "需要人工确认或正在后台运行的跨会话工作项会在这里汇总。"
                            )
                        } else {
                            ForEach(store.workItems) { workItem in
                                WorkItemCard(item: workItem)
                            }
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
            .navigationTitle("自动化")
            .refreshable {
                await store.refreshPlatformOverview()
            }
        }
    }
}

private struct AutomationCard: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    let item: AutomationItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .font(.headline)
                        .foregroundStyle(palette.textPrimary)
                    HStack(spacing: 6) {
                        HCStatusBadge(item.schedule?.displaySummary ?? "计划任务", tone: .neutral)
                        if item.silentWhenIdle {
                            HCStatusBadge("安静模式", tone: .accent)
                        }
                    }
                }
                Spacer()
                HCStatusBadge(
                    item.isActive ? "运行中" : "已暂停",
                    tone: item.isActive ? .success : .warning,
                    showDot: true
                )
            }

            if let prompt = item.prompt, !prompt.isEmpty {
                Text(prompt)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
            }

            HStack(spacing: 12) {
                if let next = item.nextRunAt {
                    let formattedNext = String(next.prefix(16)).replacingOccurrences(of: "T", with: " ")
                    Label("下次：\(formattedNext)", systemImage: "clock")
                        .font(.caption2)
                        .foregroundStyle(palette.textMuted)
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    Task { await store.runAutomationNow(item) }
                } label: {
                    Label("立即运行", systemImage: "play.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(palette.accentSoft))
                }
                .buttonStyle(.plain)

                Button {
                    Task { await store.toggleAutomation(item) }
                } label: {
                    Text(item.isActive ? "暂停" : "恢复")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(palette.surface))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .hcPaperCard()
    }
}

private struct WorkItemCard: View {
    @Environment(\.hcPalette) private var palette
    let item: WorkItem

    private var badgeInfo: (String, HCStatusTone) {
        switch item.status {
        case "waiting_human": return ("等待确认", .warning)
        case "running": return ("执行中", .accent)
        case "completed": return ("已完成", .success)
        case "failed": return ("异常", .danger)
        default: return (item.status, .neutral)
        }
    }

    var body: some View {
        let (label, tone) = badgeInfo
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                HCStatusBadge(label, tone: tone, showDot: true)
            }
            if let summary = item.summary {
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
            }
            HStack {
                if let ws = item.workspaceName {
                    Label(ws, systemImage: "square.stack.3d.up")
                }
                Spacer()
                if let updated = item.updatedAt {
                    Text(updated)
                }
            }
            .font(.caption2)
            .foregroundStyle(palette.textMuted)
        }
        .padding(14)
        .hcPaperCard()
    }
}
