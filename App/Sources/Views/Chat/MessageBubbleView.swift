import HappyClawKit
import SwiftUI

/// Content-layer message rendering: crisp solid/subtle surfaces (never Liquid Glass on content)
/// so long responses, code blocks, and step timelines remain effortless to scan.
struct MessageBubbleView: View {
    @Environment(AppStore.self) private var store
    let message: ChatMessage

    var body: some View {
        if message.isFromMe {
            assistantBubble
        } else {
            userBubble
        }
    }

    private var userBubble: some View {
        HStack {
            Spacer(minLength: 44)
            Text(message.content)
                .font(.body)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(store.accentTheme.color)
                )
                .textSelection(.enabled)
        }
    }

    private var assistantBubble: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(store.selectedWorkspace?.agentProfileAvatarEmoji ?? "⚡️")
                    .font(.caption)
                Text(message.senderName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if let steps = message.steps, !steps.isEmpty {
                StepTimelineView(steps: steps)
            }

            if !message.content.isEmpty {
                MarkdownBlockView(markdown: message.content)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
            }
        }
    }
}

struct StreamingTurnView: View {
    let reducer: StreamTurnReducer

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.mini)
                Text(reducer.statusText ?? "HappyClaw 正在处理…")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            if !reducer.steps.isEmpty {
                StepTimelineView(steps: reducer.steps)
            }

            if !reducer.partialText.isEmpty {
                MarkdownBlockView(markdown: reducer.partialText)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
            }
        }
    }
}

struct StepTimelineView: View {
    @Environment(AppStore.self) private var store
    let steps: [StreamingStep]
    @State private var expanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy) {
                    expanded.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.caption2.weight(.semibold))
                    Image(systemName: "wand.and.stars")
                        .font(.caption)
                    Text("执行步骤（\(steps.count)）")
                        .font(.caption.weight(.medium))
                    Spacer()
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground))
                )
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(steps) { step in
                        stepRow(step)
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground).opacity(0.7))
                )
            }

            // Always surface AskUserQuestion cards directly so users can tap an answer immediately.
            ForEach(questionSteps) { step in
                if let questions = step.questions {
                    ForEach(questions) { question in
                        AskUserQuestionCard(question: question)
                    }
                }
            }
        }
    }

    private var questionSteps: [StreamingStep] {
        steps.filter { ($0.questions?.isEmpty == false) }
    }

    private func stepRow(_ step: StreamingStep) -> some View {
        HStack(alignment: .top, spacing: 8) {
            stepIcon(step)
                .font(.caption)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(stepTitle(step))
                        .font(.caption.weight(.semibold))
                    if let ms = step.durationMs, ms > 0 {
                        Text(String(format: "%.1fs", Double(ms) / 1000.0))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }
                }
                if let detail = stepDetail(step), !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func stepIcon(_ step: StreamingStep) -> some View {
        switch step.status {
        case .running:
            ProgressView().controlSize(.mini)
        case .error:
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        case .done:
            switch step.kind {
            case .thinking:
                Image(systemName: "brain.head.profile").foregroundStyle(store.accentTheme.color)
            case .tool:
                Image(systemName: "wrench.and.screwdriver.fill").foregroundStyle(.secondary)
            case .task:
                Image(systemName: "checklist").foregroundStyle(store.accentTheme.color)
            case .text:
                Image(systemName: "text.bubble").foregroundStyle(.secondary)
            }
        }
    }

    private func stepTitle(_ step: StreamingStep) -> String {
        switch step.kind {
        case .thinking: return step.title ?? "思考"
        case .tool: return step.toolName ?? "工具调用"
        case .task: return step.title ?? "子任务"
        case .text: return step.progress == true ? "进展" : "说明"
        }
    }

    private func stepDetail(_ step: StreamingStep) -> String? {
        switch step.kind {
        case .thinking: return step.text
        case .tool: return step.resultPreview ?? step.summary
        case .task: return step.summary
        case .text: return step.text
        }
    }
}

struct AskUserQuestionCard: View {
    @Environment(AppStore.self) private var store
    let question: StepQuestion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(question.question, systemImage: "questionmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(store.accentTheme.color)

            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                Button {
                    Task { await store.sendCurrentDraft(overrideText: option) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(option)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                        if index < question.descriptions.count, !question.descriptions[index].isEmpty {
                            Text(question.descriptions[index])
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(store.accentTheme.color.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(store.accentTheme.color.opacity(0.25), lineWidth: 1)
        )
    }
}

/// Lightweight block-level Markdown renderer separating fenced code blocks from rich inline text.
struct MarkdownBlockView: View {
    let markdown: String

    private enum Block: Identifiable {
        case prose(id: Int, text: String)
        case code(id: Int, language: String, code: String)

        var id: Int {
            switch self {
            case let .prose(id, _), let .code(id, _, _): return id
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(parseBlocks(markdown)) { block in
                switch block {
                case let .prose(_, text):
                    if let attributed = try? AttributedString(
                        markdown: text,
                        options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
                    ) {
                        Text(attributed)
                            .font(.body)
                            .textSelection(.enabled)
                    } else {
                        Text(text)
                            .font(.body)
                            .textSelection(.enabled)
                    }
                case let .code(_, language, code):
                    VStack(alignment: .leading, spacing: 6) {
                        if !language.isEmpty {
                            Text(language.uppercased())
                                .font(.caption2.monospaced().weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            Text(code)
                                .font(.system(.footnote, design: .monospaced))
                                .textSelection(.enabled)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.tertiarySystemGroupedBackground))
                    )
                }
            }
        }
    }

    private func parseBlocks(_ source: String) -> [Block] {
        var result: [Block] = []
        var buffer: [String] = []
        var inCode = false
        var codeLang = ""
        var nextId = 0

        for line in source.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if inCode {
                    result.append(.code(id: nextId, language: codeLang, code: buffer.joined(separator: "\n")))
                    nextId += 1
                    buffer.removeAll()
                    inCode = false
                    codeLang = ""
                } else {
                    if !buffer.isEmpty {
                        result.append(.prose(id: nextId, text: buffer.joined(separator: "\n")))
                        nextId += 1
                        buffer.removeAll()
                    }
                    inCode = true
                    codeLang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                }
            } else {
                buffer.append(line)
            }
        }

        if !buffer.isEmpty {
            if inCode {
                result.append(.code(id: nextId, language: codeLang, code: buffer.joined(separator: "\n")))
            } else {
                result.append(.prose(id: nextId, text: buffer.joined(separator: "\n")))
            }
        }
        return result
    }
}
