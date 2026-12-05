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

    private enum MarkdownBlock: Identifiable {
        case heading(id: Int, level: Int, text: String)
        case bullet(id: Int, text: String)
        case numbered(id: Int, index: String, text: String)
        case codeBlock(id: Int, language: String, code: String)
        case paragraph(id: Int, text: String)

        var id: Int {
            switch self {
            case .heading(let id, _, _),
                 .bullet(let id, _),
                 .numbered(let id, _, _),
                 .codeBlock(let id, _, _),
                 .paragraph(let id, _):
                return id
            }
        }
    }

    private var blocks: [MarkdownBlock] {
        var result: [MarkdownBlock] = []
        let lines = content.components(separatedBy: .newlines)
        var i = 0
        var nextId = 0

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                i += 1
                continue
            }

            if trimmed.hasPrefix("```") {
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                i += 1
                while i < lines.count && !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    codeLines.append(lines[i])
                    i += 1
                }
                if i < lines.count { i += 1 }
                result.append(.codeBlock(id: nextId, language: lang, code: codeLines.joined(separator: "\n")))
                nextId += 1
                continue
            }

            if trimmed.hasPrefix("### ") {
                result.append(.heading(id: nextId, level: 3, text: String(trimmed.dropFirst(4))))
                nextId += 1
                i += 1
                continue
            }
            if trimmed.hasPrefix("## ") {
                result.append(.heading(id: nextId, level: 2, text: String(trimmed.dropFirst(3))))
                nextId += 1
                i += 1
                continue
            }
            if trimmed.hasPrefix("# ") {
                result.append(.heading(id: nextId, level: 1, text: String(trimmed.dropFirst(2))))
                nextId += 1
                i += 1
                continue
            }

            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ") {
                result.append(.bullet(id: nextId, text: String(trimmed.dropFirst(2))))
                nextId += 1
                i += 1
                continue
            }

            if let dotIdx = trimmed.firstIndex(of: "."),
               dotIdx > trimmed.startIndex,
               trimmed[..<dotIdx].allSatisfy(\.isNumber),
               trimmed.index(after: dotIdx) < trimmed.endIndex,
               trimmed[trimmed.index(after: dotIdx)] == " " {
                let num = String(trimmed[..<dotIdx])
                let rest = String(trimmed[trimmed.index(dotIdx, offsetBy: 2)...])
                result.append(.numbered(id: nextId, index: num, text: rest))
                nextId += 1
                i += 1
                continue
            }

            var paraLines: [String] = [line]
            i += 1
            while i < lines.count {
                let peek = lines[i].trimmingCharacters(in: .whitespaces)
                if peek.isEmpty || peek.hasPrefix("# ") || peek.hasPrefix("## ") || peek.hasPrefix("### ") ||
                    peek.hasPrefix("- ") || peek.hasPrefix("* ") || peek.hasPrefix("• ") || peek.hasPrefix("```") {
                    break
                }
                paraLines.append(lines[i])
                i += 1
            }
            result.append(.paragraph(id: nextId, text: paraLines.joined(separator: "\n")))
            nextId += 1
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(blocks) { block in
                switch block {
                case .heading(_, let level, let text):
                    inlineText(text)
                        .font(level == 1 ? .title3.weight(.bold) : (level == 2 ? .headline.weight(.bold) : .subheadline.weight(.semibold)))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.top, level == 1 ? 6 : 4)
                case .bullet(_, let text):
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Text("•")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                        inlineText(text)
                            .font(palette.proseFont(size: 16))
                            .foregroundStyle(palette.textPrimary)
                            .lineSpacing(4.5)
                    }
                    .padding(.leading, 2)
                case .numbered(_, let index, let text):
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(index).")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.textSecondary)
                        inlineText(text)
                            .font(palette.proseFont(size: 16))
                            .foregroundStyle(palette.textPrimary)
                            .lineSpacing(4.5)
                    }
                    .padding(.leading, 2)
                case .codeBlock(_, let language, let code):
                    VStack(alignment: .leading, spacing: 6) {
                        if !language.isEmpty {
                            Text(language)
                                .font(.caption2.weight(.semibold).monospaced())
                                .foregroundStyle(palette.textMuted)
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            Text(code)
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(palette.textPrimary)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(palette.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(palette.border.opacity(0.75), lineWidth: 0.7)
                            )
                    )
                case .paragraph(_, let text):
                    inlineText(text)
                        .font(palette.proseFont(size: 16))
                        .foregroundStyle(palette.textPrimary)
                        .lineSpacing(4.5)
                }
            }
        }
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func inlineText(_ raw: String) -> some View {
        if let attributed = try? AttributedString(
            markdown: raw,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            Text(attributed)
        } else {
            Text(raw)
        }
    }
}

// MARK: - Floating Liquid Glass Composer Dock

struct GlassChatComposer: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    private var activeModelLabel: String {
        let raw = store.activeModelSummary.model
        if raw.isEmpty { return "自动模型" }
        if let match = store.activeModelOptions.first(where: { $0.model == raw }) {
            let title = match.displayName
            return title.count > 14 ? String(title.prefix(13)) + "…" : title
        }
        let cleaned = raw.components(separatedBy: "/").last ?? raw
        return cleaned.count > 14 ? String(cleaned.prefix(13)) + "…" : cleaned
    }

    var body: some View {
        @Bindable var bindableStore = store
        let streaming = store.activeReducer.isStreaming
        let canSend = !store.composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        VStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 10) {
                TextField("给 HappyClaw 发消息…", text: $bindableStore.composerText, axis: .vertical)
                    .lineLimit(1 ... 5)
                    .font(.body)
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 16)
                    .padding(.top, 13)

                HStack(spacing: 8) {
                    // Tinted Glass Model Selector Pill
                    Menu {
                        if store.activeModelOptions.isEmpty {
                            Button("打开检查器配置模型") {
                                store.inspectorPresented = true
                            }
                        } else {
                            ForEach(store.activeModelOptions) { option in
                                Button {
                                    Task { await store.selectModel(option) }
                                } label: {
                                    if store.activeModelSummary.model == option.model {
                                        Label(option.displayName, systemImage: "checkmark")
                                    } else {
                                        Text(option.displayName)
                                    }
                                }
                            }
                            if store.activeModelSummary.isCustomSelection {
                                Divider()
                                Button("恢复工作区默认模型") {
                                    Task { await store.resetModelToDefault() }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                                .font(.caption2.weight(.semibold))
                            Text(activeModelLabel)
                                .lineLimit(1)
                        }
                        .hcGlassPillToggle(isActive: true)
                    }

                    // Tinted Glass Follow-up Mode Toggle Pill (Queue vs Steer)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.composerFollowUpMode = store.composerFollowUpMode == .steer ? .queue : .steer
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: store.composerFollowUpMode == .steer ? "bolt.fill" : "text.line.last.and.arrowtriangle.forward")
                                .font(.caption2.weight(.semibold))
                            Text(store.composerFollowUpMode == .steer ? "插队引导" : "排队发送")
                                .lineLimit(1)
                        }
                        .hcGlassPillToggle(isActive: store.composerFollowUpMode == .steer)
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 4)

                    // Circular Glass Utility Menu (+)
                    Menu {
                        Button {
                            store.inspectorPresented.toggle()
                        } label: {
                            Label("会话检查器与文件", systemImage: "sidebar.right")
                        }
                        if let wsJid = store.selectedWorkspaceJid {
                            Button {
                                Task { await store.createSession(in: wsJid) }
                            } label: {
                                Label("新建会话", systemImage: "square.and.pencil")
                            }
                        }
                        Divider()
                        Button(role: .destructive) {
                            Task { await store.clearActiveHistory() }
                        } label: {
                            Label("清空当前会话上下文", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(
                                Circle()
                                    .fill(palette.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                                    .overlay(
                                        Circle().strokeBorder(
                                            palette.isDark ? Color.white.opacity(0.18) : palette.border.opacity(0.85),
                                            lineWidth: 0.75
                                        )
                                    )
                            )
                    }

                    // Circular Primary Action Button (Send / Stop)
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
                        .accessibilityLabel("停止生成")
                    } else {
                        Button {
                            Task { await store.sendCurrentDraft() }
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(canSend ? palette.onAccent : palette.textMuted)
                                .frame(width: 34, height: 34)
                                .background(
                                    Circle()
                                        .fill(canSend ? palette.accent : (palette.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05)))
                                        .overlay(
                                            Circle().strokeBorder(
                                                canSend ? Color.clear : (palette.isDark ? Color.white.opacity(0.16) : palette.border.opacity(0.8)),
                                                lineWidth: 0.75
                                            )
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!canSend || store.isSending)
                        .accessibilityLabel("发送消息")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 11)
            }
            .hcConcentricLiquidGlass(radius: .composer, interactive: true)

            Text("回答由 HappyClaw AI 生成，仅供参考")
                .font(.caption2)
                .foregroundStyle(palette.textMuted.opacity(0.75))
        }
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
