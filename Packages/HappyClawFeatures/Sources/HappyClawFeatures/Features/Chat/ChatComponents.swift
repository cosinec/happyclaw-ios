import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens
import HappyClawKit

// MARK: - Message Row (Bot isFromMe == true -> Assistant Left; User isFromMe == false -> Right Bubble)

struct ChatMessageRow: View {
    @Environment(\.hcPalette) private var palette
    let message: ChatMessage
    @State private var expandSteps = false

    private var isAssistant: Bool { message.isFromMe }

    var body: some View {
        if isAssistant {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    HCBrandMark(size: 22)
                    Text(message.senderName.isEmpty ? "HappyClaw" : message.senderName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                }

                if let steps = message.steps, !steps.isEmpty {
                    StepsTraceDisclosure(steps: steps, isExpanded: $expandSteps)
                }

                MarkdownProseText(content: message.content)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.trailing, 12)
        } else {
            HStack {
                Spacer(minLength: 44)
                Text(message.content)
                    .font(.body)
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(palette.userBubble)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(palette.border.opacity(0.7), lineWidth: 0.6)
                            )
                    )
            }
        }
    }
}

struct StreamingTurnRow: View {
    @Environment(\.hcPalette) private var palette
    let reducer: StreamTurnReducer
    @State private var expandSteps = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HCBrandMark(size: 22)
                Text("HappyClaw")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                HCStatusBadge("生成中", tone: .accent, showDot: true)
            }

            if !reducer.steps.isEmpty {
                StepsTraceDisclosure(steps: reducer.steps, isExpanded: $expandSteps)
            }

            if !reducer.partialText.isEmpty {
                MarkdownProseText(content: reducer.partialText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 12)
    }
}

private struct StepsTraceDisclosure: View {
    @Environment(\.hcPalette) private var palette
    let steps: [StreamingStep]
    @Binding var isExpanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.accent)
                    Text("已执行 \(steps.count) 步推理与工具调用")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.textMuted)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(steps) { step in
                        let stepTitle = step.title ?? step.toolName ?? step.skillName ?? (step.kind == .thinking ? "思考过程" : "工具执行")
                        let stepDetail = step.summary ?? step.text ?? step.resultPreview
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: step.kind == .thinking ? "brain" : "wrench.and.screwdriver")
                                .font(.caption2)
                                .foregroundStyle(step.status == .running ? palette.accent : palette.textMuted)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(stepTitle)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                if let detail = stepDetail, !detail.isEmpty {
                                    Text(detail)
                                        .font(.caption2)
                                        .foregroundStyle(palette.textMuted)
                                        .lineLimit(3)
                                }
                            }
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(palette.border.opacity(0.75), lineWidth: 0.7)
                )
        )
    }
}

private struct MarkdownProseText: View {
    @Environment(\.hcPalette) private var palette
    let content: String

    var body: some View {
        if let attributed = try? AttributedString(
            markdown: content,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            Text(attributed)
                .font(palette.proseFont(size: 16))
                .foregroundStyle(palette.textPrimary)
                .lineSpacing(4.5)
                .textSelection(.enabled)
        } else {
            Text(content)
                .font(palette.proseFont(size: 16))
                .foregroundStyle(palette.textPrimary)
                .lineSpacing(4.5)
                .textSelection(.enabled)
        }
    }
}

// MARK: - Floating Liquid Glass Composer

struct GlassChatComposer: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        @Bindable var bindableStore = store
        let streaming = store.activeReducer.isStreaming
        let canSend = !store.composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        HStack(alignment: .bottom, spacing: 8) {
            Menu {
                Button("排队发送（默认）") { store.composerFollowUpMode = .queue }
                Button("立即插队引导（Steer）") { store.composerFollowUpMode = .steer }
                Divider()
                Button("清空当前会话上下文", role: .destructive) {
                    Task { await store.clearActiveHistory() }
                }
            } label: {
                Image(systemName: store.composerFollowUpMode == .steer ? "bolt.circle.fill" : "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(store.composerFollowUpMode == .steer ? palette.accent : palette.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(palette.surface.opacity(0.75)))
            }

            TextField("给 HappyClaw 发消息…", text: $bindableStore.composerText, axis: .vertical)
                .lineLimit(1 ... 5)
                .font(.body)
                .foregroundStyle(palette.textPrimary)
                .padding(.vertical, 7)

            if streaming {
                Button {
                    Task { await store.stopActiveSession() }
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(palette.danger))
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    Task { await store.sendCurrentDraft() }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(canSend ? palette.onAccent : palette.textMuted)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(canSend ? palette.accent : palette.surface))
                }
                .buttonStyle(.plain)
                .disabled(!canSend || store.isSending)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .hcConcentricLiquidGlass(radius: .composer, interactive: true)
    }
}

// MARK: - Adaptive Session Inspector (Trailing Column on Regular Width / Sheet on Compact Width)

struct SessionInspectorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    @Environment(\.dismiss) private var dismiss
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    private var showsDismissButton: Bool {
        #if os(iOS)
        return horizontalSizeClass == .compact
        #else
        return false
        #endif
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Context Usage
                    VStack(alignment: .leading, spacing: 10) {
                        HCSectionHeader("上下文窗口", trailing: usagePercentText)
                        VStack(alignment: .leading, spacing: 8) {
                            ProgressView(value: min(1.0, max(0.0, (store.activeContextUsage?.percentage ?? 0) / 100.0)))
                                .tint(palette.accent)
                            HStack {
                                Text("已使用 \(store.activeContextUsage?.usedTokens ?? 0) tokens")
                                Spacer()
                                Text("上限 \(store.activeContextUsage?.contextWindow ?? 200_000)")
                            }
                            .font(.caption)
                            .foregroundStyle(palette.textMuted)
                        }
                        .padding(14)
                        .hcPaperCard()
                    }

                    // Model Switcher
                    VStack(alignment: .leading, spacing: 10) {
                        HCSectionHeader("模型与推理强度", trailing: store.activeModelSummary.effort)
                        if store.activeModelSummary.isCustomSelection {
                            Button {
                                Task { await store.resetModelToDefault() }
                            } label: {
                                HStack {
                                    Label("恢复工作区默认模型", systemImage: "arrow.counterclockwise")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(palette.accent)
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .hcPaperCard(cornerRadius: 12)
                            }
                            .buttonStyle(.plain)
                        }
                        VStack(spacing: 8) {
                            ForEach(store.activeModelOptions) { option in
                                let isCurrent = store.activeModelSummary.model == option.model &&
                                    (store.activeModelSummary.modelConfigId == nil ||
                                     option.modelConfigId == nil ||
                                     store.activeModelSummary.modelConfigId == option.modelConfigId)
                                Button {
                                    Task { await store.selectModel(option) }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(option.displayName)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(palette.textPrimary)
                                            Text(option.provider ?? "HappyClaw Provider")
                                                .font(.caption2)
                                                .foregroundStyle(palette.textMuted)
                                        }
                                        Spacer()
                                        if isCurrent {
                                            HCStatusBadge("当前", tone: .accent)
                                        }
                                    }
                                    .padding(12)
                                    .hcPaperCard(cornerRadius: 14)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Workspace Files
                    VStack(alignment: .leading, spacing: 10) {
                        HCSectionHeader("工作区文件", trailing: "\(store.activeFiles.count) 项")
                        VStack(spacing: 0) {
                            ForEach(store.activeFiles) { file in
                                HStack(spacing: 10) {
                                    Image(systemName: file.isDirectory ? "folder.fill" : "doc.text")
                                        .foregroundStyle(file.isDirectory ? palette.accent : palette.textSecondary)
                                    Text(file.name)
                                        .font(.subheadline)
                                        .foregroundStyle(palette.textPrimary)
                                    Spacer()
                                    if let size = file.size {
                                        Text("\(size) B")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(palette.textMuted)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                if file.id != store.activeFiles.last?.id {
                                    Divider().padding(.leading, 40)
                                }
                            }
                        }
                        .hcPaperCard()
                    }
                }
                .padding(16)
            }
            .background(palette.canvas.ignoresSafeArea())
            .navigationTitle("会话检查器")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if showsDismissButton {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") {
                            store.inspectorPresented = false
                            dismiss()
                        }
                    }
                }
            }
        }
    }

    private var usagePercentText: String {
        guard let pct = store.activeContextUsage?.percentage else { return "—" }
        return String(format: "%.1f%%", pct)
    }
}
