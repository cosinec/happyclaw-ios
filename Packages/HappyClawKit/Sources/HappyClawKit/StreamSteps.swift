import Foundation

/// Swift 1:1 counterpart of HappyClaw's `shared/stream-steps.ts`.
/// Keeps the ordered steps of one streamed reply: reasoning bursts, tool calls,
/// sub-agents, and commentary/progress passages.
public enum StepKind: String, Codable, Sendable {
    case thinking
    case tool
    case task
    case text
}

public enum StepStatus: String, Codable, Sendable {
    case running
    case done
    case error
}

public struct StepQuestion: Codable, Sendable, Equatable, Identifiable {
    public var id: String { question }
    public let question: String
    public let multiSelect: Bool
    public let options: [String]
    public let descriptions: [String]

    public init(
        question: String,
        multiSelect: Bool = false,
        options: [String],
        descriptions: [String] = []
    ) {
        self.question = question
        self.multiSelect = multiSelect
        self.options = options
        self.descriptions = descriptions
    }
}

public struct StreamingStep: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let kind: StepKind
    public let at: TimeInterval
    public var endedAt: TimeInterval?
    public var status: StepStatus
    public var text: String?
    public var title: String?
    public var durationMs: Int?
    public var toolUseId: String?
    public var toolName: String?
    public var skillName: String?
    public var summary: String?
    public var resultPreview: String?
    public var taskId: String?
    public var commentary: Bool?
    public var progress: Bool?
    public var questions: [StepQuestion]?

    public init(
        id: String,
        kind: StepKind,
        at: TimeInterval = Date().timeIntervalSince1970 * 1000,
        endedAt: TimeInterval? = nil,
        status: StepStatus = .running,
        text: String? = nil,
        title: String? = nil,
        durationMs: Int? = nil,
        toolUseId: String? = nil,
        toolName: String? = nil,
        skillName: String? = nil,
        summary: String? = nil,
        resultPreview: String? = nil,
        taskId: String? = nil,
        commentary: Bool? = nil,
        progress: Bool? = nil,
        questions: [StepQuestion]? = nil
    ) {
        self.id = id
        self.kind = kind
        self.at = at
        self.endedAt = endedAt
        self.status = status
        self.text = text
        self.title = title
        self.durationMs = durationMs
        self.toolUseId = toolUseId
        self.toolName = toolName
        self.skillName = skillName
        self.summary = summary
        self.resultPreview = resultPreview
        self.taskId = taskId
        self.commentary = commentary
        self.progress = progress
        self.questions = questions
    }
}

/// Pure, testable reducer for one active streaming turn.
public struct StreamTurnReducer: Sendable, Equatable {
    public private(set) var partialText: String = ""
    public private(set) var steps: [StreamingStep] = []
    public private(set) var statusText: String?
    public private(set) var isStreaming: Bool = false

    private var counter: Int = 0

    public init() {}

    public mutating func reset() {
        partialText = ""
        steps = []
        statusText = nil
        isStreaming = false
        counter = 0
    }

    public mutating func start() {
        isStreaming = true
    }

    public mutating func apply(_ event: StreamEventPayload, nowMs: TimeInterval = Date().timeIntervalSince1970 * 1000) {
        isStreaming = true
        switch event.eventType {
        case "text_delta":
            if let delta = event.text, !delta.isEmpty {
                closeOpenThinking(at: nowMs)
                partialText += delta
            }

        case "commentary":
            if let text = event.text, !text.isEmpty {
                closeOpenThinking(at: nowMs)
                steps.append(
                    StreamingStep(
                        id: nextId(prefix: "commentary"),
                        kind: .text,
                        at: nowMs,
                        endedAt: nowMs,
                        status: .done,
                        text: text,
                        commentary: true,
                        progress: event.progress
                    )
                )
            }

        case "thinking_start":
            if steps.last?.kind != .thinking || steps.last?.status != .running {
                steps.append(
                    StreamingStep(
                        id: nextId(prefix: "thinking"),
                        kind: .thinking,
                        at: nowMs,
                        status: .running,
                        text: ""
                    )
                )
            }

        case "thinking_delta":
            guard let delta = event.text, !delta.isEmpty else { return }
            if let idx = lastOpenThinkingIndex() {
                let updated = (steps[idx].text ?? "") + delta
                steps[idx].text = updated
                steps[idx].title = Self.extractThinkingTitle(from: updated)
            } else {
                steps.append(
                    StreamingStep(
                        id: nextId(prefix: "thinking"),
                        kind: .thinking,
                        at: nowMs,
                        status: .running,
                        text: delta,
                        title: Self.extractThinkingTitle(from: delta)
                    )
                )
            }

        case "thinking_end":
            closeOpenThinking(at: nowMs, durationMs: event.thinkingDurationMs)

        case "tool_use_start":
            closeOpenThinking(at: nowMs)
            let toolId = event.toolUseId ?? nextId(prefix: "tool")
            let name = event.toolName ?? "Tool"
            if let idx = steps.lastIndex(where: { $0.kind == .tool && $0.toolUseId == toolId }) {
                steps[idx].summary = event.toolInputSummary ?? steps[idx].summary
                steps[idx].skillName = event.skillName ?? steps[idx].skillName
                if let q = event.questions, !q.isEmpty {
                    steps[idx].questions = q
                }
            } else {
                steps.append(
                    StreamingStep(
                        id: toolId,
                        kind: .tool,
                        at: nowMs,
                        status: .running,
                        toolUseId: toolId,
                        toolName: name,
                        skillName: event.skillName,
                        summary: event.toolInputSummary,
                        questions: event.questions
                    )
                )
            }

        case "tool_progress":
            guard let toolId = event.toolUseId,
                  let idx = steps.lastIndex(where: { $0.kind == .tool && $0.toolUseId == toolId }) else {
                return
            }
            if let summary = event.toolInputSummary, !summary.isEmpty {
                steps[idx].summary = summary
            }

        case "tool_use_end", "tool_result":
            let toolId = event.toolUseId
            let idx = toolId.flatMap { id in
                steps.lastIndex(where: { $0.kind == .tool && $0.toolUseId == id })
            } ?? steps.lastIndex(where: { $0.kind == .tool && $0.status == .running })
            if let idx {
                steps[idx].endedAt = nowMs
                steps[idx].status = (event.isError == true) ? .error : .done
                if let preview = event.toolResultPreview, !preview.isEmpty {
                    steps[idx].resultPreview = preview
                }
            }

        case "task_start":
            closeOpenThinking(at: nowMs)
            let taskId = event.taskId ?? nextId(prefix: "task")
            steps.append(
                StreamingStep(
                    id: taskId,
                    kind: .task,
                    at: nowMs,
                    status: .running,
                    title: event.taskDescription ?? event.summary ?? "子任务",
                    summary: event.summary,
                    taskId: taskId
                )
            )

        case "task_progress", "task_updated":
            guard let taskId = event.taskId,
                  let idx = steps.lastIndex(where: { $0.kind == .task && $0.taskId == taskId }) else {
                return
            }
            if let summary = event.summary, !summary.isEmpty {
                steps[idx].summary = summary
            }

        case "task_notification":
            guard let taskId = event.taskId,
                  let idx = steps.lastIndex(where: { $0.kind == .task && $0.taskId == taskId }) else {
                return
            }
            steps[idx].endedAt = nowMs
            steps[idx].status = (event.taskStatus == "failed" || event.taskStatus == "stopped") ? .error : .done
            if let summary = event.summary, !summary.isEmpty {
                steps[idx].summary = summary
            }

        case "status":
            statusText = event.statusText ?? event.text

        default:
            break
        }
    }

    public mutating func finish(at nowMs: TimeInterval = Date().timeIntervalSince1970 * 1000) {
        for idx in steps.indices where steps[idx].status == .running {
            steps[idx].status = .done
            steps[idx].endedAt = nowMs
        }
        statusText = nil
        isStreaming = false
    }

    private mutating func nextId(prefix: String) -> String {
        counter += 1
        return "\(prefix)-\(counter)"
    }

    private func lastOpenThinkingIndex() -> Int? {
        steps.lastIndex(where: { $0.kind == .thinking && $0.status == .running })
    }

    private mutating func closeOpenThinking(at nowMs: TimeInterval, durationMs: Int? = nil) {
        guard let idx = lastOpenThinkingIndex() else { return }
        steps[idx].status = .done
        steps[idx].endedAt = nowMs
        steps[idx].durationMs = durationMs ?? max(0, Int(nowMs - steps[idx].at))
    }

    public static func extractThinkingTitle(from text: String) -> String? {
        for rawLine in text.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let cleaned = line
                .replacingOccurrences(of: "**", with: "")
                .replacingOccurrences(of: "#", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty {
                return cleaned.count > 60 ? String(cleaned.prefix(59)) + "…" : cleaned
            }
        }
        return nil
    }
}

public struct StreamEventPayload: Sendable, Equatable {
    public let eventType: String
    public let text: String?
    public let thinkingDurationMs: Int?
    public let toolUseId: String?
    public let toolName: String?
    public let skillName: String?
    public let toolInputSummary: String?
    public let toolResultPreview: String?
    public let isError: Bool?
    public let taskId: String?
    public let taskDescription: String?
    public let taskStatus: String?
    public let summary: String?
    public let statusText: String?
    public let progress: Bool?
    public let questions: [StepQuestion]?

    public init(
        eventType: String,
        text: String? = nil,
        thinkingDurationMs: Int? = nil,
        toolUseId: String? = nil,
        toolName: String? = nil,
        skillName: String? = nil,
        toolInputSummary: String? = nil,
        toolResultPreview: String? = nil,
        isError: Bool? = nil,
        taskId: String? = nil,
        taskDescription: String? = nil,
        taskStatus: String? = nil,
        summary: String? = nil,
        statusText: String? = nil,
        progress: Bool? = nil,
        questions: [StepQuestion]? = nil
    ) {
        self.eventType = eventType
        self.text = text
        self.thinkingDurationMs = thinkingDurationMs
        self.toolUseId = toolUseId
        self.toolName = toolName
        self.skillName = skillName
        self.toolInputSummary = toolInputSummary
        self.toolResultPreview = toolResultPreview
        self.isError = isError
        self.taskId = taskId
        self.taskDescription = taskDescription
        self.taskStatus = taskStatus
        self.summary = summary
        self.statusText = statusText
        self.progress = progress
        self.questions = questions
    }
}
