import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens
import HappyClawKit

struct UsageBillingFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let billing = store.billingBalance {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(billing.planName)
                                    .font(.headline)
                                    .foregroundStyle(palette.textPrimary)
                                Text(billing.balanceDisplay)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.accent)
                            }
                            Spacer()
                            HCStatusBadge(billing.autoRenew ? "自动续费" : "按量计费", tone: .success)
                        }
                        ProgressView(value: min(1.0, max(0.0, billing.quotaUsedRatio)))
                            .tint(palette.accent)
                        Text("本周期额度已使用 \(Int(billing.quotaUsedRatio * 100))%")
                            .font(.caption2)
                            .foregroundStyle(palette.textMuted)
                    }
                    .padding(16)
                    .hcPaperCard()
                }

                if let usage = store.usageSummary {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        HCMetricTile(
                            title: "总 Token 消耗",
                            value: formattedNumber(usage.totalTokens),
                            subtitle: "累计 \(usage.totalRequests) 次请求",
                            icon: "bolt.fill"
                        )
                        HCMetricTile(
                            title: "缓存命中率",
                            value: usage.cacheHitRate.map { "\(Int($0 * 100))%" } ?? "—",
                            subtitle: usage.estimatedCostUSD.map { String(format: "估算 $%.2f", $0) },
                            icon: "arrow.triangle.2.circlepath"
                        )
                    }

                    if !usage.byModel.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HCSectionHeader("分模型用量分布")
                            let maxTotal = max(1, usage.byModel.map(\.totalTokens).max() ?? 1)
                            VStack(spacing: 12) {
                                ForEach(usage.byModel) { stat in
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text(stat.model)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(palette.textPrimary)
                                            Spacer()
                                            Text(formattedNumber(stat.totalTokens))
                                                .font(.caption.weight(.semibold).monospacedDigit())
                                                .foregroundStyle(palette.textSecondary)
                                        }
                                        ProgressView(value: Double(stat.totalTokens) / Double(maxTotal))
                                            .tint(palette.accent)
                                        HStack {
                                            Text("输入 \(formattedNumber(stat.inputTokens)) · 输出 \(formattedNumber(stat.outputTokens))")
                                            Spacer()
                                            if let cost = stat.costUSD {
                                                Text(String(format: "$%.2f", cost))
                                            }
                                        }
                                        .font(.caption2)
                                        .foregroundStyle(palette.textMuted)
                                    }
                                    if stat.id != usage.byModel.last?.id {
                                        Divider()
                                    }
                                }
                            }
                            .padding(14)
                            .hcPaperCard()
                        }
                    }
                } else {
                    HCEmptyStateView(
                        icon: "chart.bar.xaxis",
                        title: "暂无用量统计",
                        subtitle: "连接服务器并产生对话后将自动汇总 Token 用量与成本。"
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
        }
        .background(palette.canvas.ignoresSafeArea())
        .navigationTitle("用量与计费")
        .refreshable { await store.refreshPlatformOverview() }
    }

    private func formattedNumber(_ n: Int) -> String {
        if n >= 1_000_000 { return String(format: "%.2fM", Double(n) / 1_000_000) }
        if n >= 1_000 { return String(format: "%.1fK", Double(n) / 1_000) }
        return "\(n)"
    }
}

struct MonitorFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                let status = store.monitorStatus
                HStack(spacing: 12) {
                    Image(systemName: (status?.healthy ?? true) ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                        .font(.title)
                        .foregroundStyle((status?.healthy ?? true) ? palette.success : palette.warning)
                    VStack(alignment: .leading, spacing: 3) {
                        Text((status?.healthy ?? true) ? "系统运行健康" : "检测到异常指标")
                            .font(.headline)
                            .foregroundStyle(palette.textPrimary)
                        Text("\(status?.version ?? "HappyClaw") · \(status?.uptimeDisplay ?? "在线")")
                            .font(.caption)
                            .foregroundStyle(palette.textMuted)
                    }
                    Spacer()
                }
                .padding(16)
                .hcPaperCard()

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    HCMetricTile(
                        title: "活跃会话",
                        value: "\(status?.activeSessions ?? 0)",
                        subtitle: "实时并发上下文",
                        icon: "bubble.left.and.text.bubble.right"
                    )
                    HCMetricTile(
                        title: "运行中容器",
                        value: "\(status?.activeContainers ?? 0)",
                        subtitle: "隔离执行环境",
                        icon: "shippingbox"
                    )
                }

                VStack(alignment: .leading, spacing: 8) {
                    HCSectionHeader("连接诊断")
                    VStack(spacing: 10) {
                        diagRow("服务端地址", store.serverURLString.isEmpty ? "未配置" : store.serverURLString)
                        Divider()
                        diagRow("WebSocket 流式通道", store.wsConnected ? "已连接" : "未连接")
                        Divider()
                        diagRow("运行模式", store.isDemoMode ? "Demo 模拟环境" : "Live 真实服务端")
                    }
                    .padding(14)
                    .hcPaperCard()
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
        }
        .background(palette.canvas.ignoresSafeArea())
        .navigationTitle("系统监控")
        .refreshable { await store.refreshPlatformOverview() }
    }

    private func diagRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
        }
    }
}
