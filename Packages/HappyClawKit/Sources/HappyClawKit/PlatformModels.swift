import Foundation

// MARK: - Agent Profiles (/api/agent-profiles)

public struct AgentProfile: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let avatarEmoji: String?
    public let avatarColor: String?
    public let identityPrompt: String?
    public let soulPrompt: String?
    public let agentsPrompt: String?
    public let toolsPrompt: String?
    public let isBuiltIn: Bool
    public let workspaceCount: Int
    public let modelSummary: String?
    public let tags: [String]
    public let updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, name, tags, model
        case avatarEmoji = "avatar_emoji"
        case avatarColor = "avatar_color"
        case identityPrompt = "identity_prompt"
        case soulPrompt = "soul_prompt"
        case agentsPrompt = "agents_prompt"
        case toolsPrompt = "tools_prompt"
        case isBuiltIn = "is_built_in"
        case isDefault = "is_default"
        case workspaceCount = "workspace_count"
        case modelSummary = "model_summary"
        case updatedAt = "updated_at"
    }

    public init(
        id: String,
        name: String,
        avatarEmoji: String? = "✦",
        avatarColor: String? = nil,
        identityPrompt: String? = nil,
        soulPrompt: String? = nil,
        agentsPrompt: String? = nil,
        toolsPrompt: String? = nil,
        isBuiltIn: Bool = false,
        workspaceCount: Int = 0,
        modelSummary: String? = nil,
        tags: [String] = [],
        updatedAt: String? = nil
    ) {
        self.id = id
        self.name = name
        self.avatarEmoji = avatarEmoji
        self.avatarColor = avatarColor
        self.identityPrompt = identityPrompt
        self.soulPrompt = soulPrompt
        self.agentsPrompt = agentsPrompt
        self.toolsPrompt = toolsPrompt
        self.isBuiltIn = isBuiltIn
        self.workspaceCount = workspaceCount
        self.modelSummary = modelSummary
        self.tags = tags
        self.updatedAt = updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        avatarEmoji = try c.decodeIfPresent(String.self, forKey: .avatarEmoji)
        avatarColor = try c.decodeIfPresent(String.self, forKey: .avatarColor)
        identityPrompt = try c.decodeIfPresent(String.self, forKey: .identityPrompt)
        soulPrompt = try c.decodeIfPresent(String.self, forKey: .soulPrompt)
        agentsPrompt = try c.decodeIfPresent(String.self, forKey: .agentsPrompt)
        toolsPrompt = try c.decodeIfPresent(String.self, forKey: .toolsPrompt)
        let builtIn = try c.decodeIfPresent(Bool.self, forKey: .isBuiltIn)
        let isDefault = try c.decodeIfPresent(Bool.self, forKey: .isDefault)
        isBuiltIn = builtIn ?? isDefault ?? false
        workspaceCount = try c.decodeIfPresent(Int.self, forKey: .workspaceCount) ?? 0
        let summary = try c.decodeIfPresent(String.self, forKey: .modelSummary)
        let rawModel = try c.decodeIfPresent(String.self, forKey: .model)
        modelSummary = summary ?? rawModel
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(avatarEmoji, forKey: .avatarEmoji)
        try c.encodeIfPresent(avatarColor, forKey: .avatarColor)
        try c.encodeIfPresent(identityPrompt, forKey: .identityPrompt)
        try c.encodeIfPresent(soulPrompt, forKey: .soulPrompt)
        try c.encodeIfPresent(agentsPrompt, forKey: .agentsPrompt)
        try c.encodeIfPresent(toolsPrompt, forKey: .toolsPrompt)
        try c.encode(isBuiltIn, forKey: .isBuiltIn)
        try c.encode(workspaceCount, forKey: .workspaceCount)
        try c.encodeIfPresent(modelSummary, forKey: .modelSummary)
        try c.encode(tags, forKey: .tags)
        try c.encodeIfPresent(updatedAt, forKey: .updatedAt)
    }
}

// MARK: - Automations & Work Items (/api/automations, /api/work-items)

public struct AutomationSchedule: Codable, Sendable, Equatable {
    public let kind: String
    public let cronExpr: String?
    public let intervalMs: Int?
    public let runAt: String?
    public let timezone: String?

    public init(
        kind: String,
        cronExpr: String? = nil,
        intervalMs: Int? = nil,
        runAt: String? = nil,
        timezone: String? = nil
    ) {
        self.kind = kind
        self.cronExpr = cronExpr
        self.intervalMs = intervalMs
        self.runAt = runAt
        self.timezone = timezone
    }

    public var displaySummary: String {
        switch kind {
        case "cron":
            return cronExpr ?? "Cron 计划"
        case "interval":
            if let ms = intervalMs {
                let mins = max(1, ms / 60_000)
                return "每 \(mins) 分钟"
            }
            return "定时间隔"
        case "once":
            return runAt ?? "单次执行"
        default:
            return "手动触发"
        }
    }
}

public struct AutomationItem: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let prompt: String?
    public let status: String
    public let schedule: AutomationSchedule?
    public let silentWhenIdle: Bool
    public let nextRunAt: String?
    public let lastRunAt: String?
    public let lastRunStatus: String?
    public let workspaceJid: String?
    public let revision: Int?

    public var isActive: Bool {
        status == "active" || status == "enabled" || status == "running"
    }

    public init(
        id: String,
        name: String,
        prompt: String? = nil,
        status: String = "active",
        schedule: AutomationSchedule? = nil,
        silentWhenIdle: Bool = false,
        nextRunAt: String? = nil,
        lastRunAt: String? = nil,
        lastRunStatus: String? = nil,
        workspaceJid: String? = nil,
        revision: Int? = 1
    ) {
        self.id = id
        self.name = name
        self.prompt = prompt
        self.status = status
        self.schedule = schedule
        self.silentWhenIdle = silentWhenIdle
        self.nextRunAt = nextRunAt
        self.lastRunAt = lastRunAt
        self.lastRunStatus = lastRunStatus
        self.workspaceJid = workspaceJid
        self.revision = revision
    }

    enum CodingKeys: String, CodingKey {
        case id, name, prompt, scriptCommand, status, schedule, revision
        case silentWhenIdle, nextRunAt, nextFireAt, lastRunAt, lastFiredAt, lastRunStatus, workspaceJid
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        let rawPrompt = try c.decodeIfPresent(String.self, forKey: .prompt)
        let rawScript = try c.decodeIfPresent(String.self, forKey: .scriptCommand)
        if let rawPrompt, !rawPrompt.isEmpty {
            prompt = rawPrompt
        } else if let rawScript, !rawScript.isEmpty {
            prompt = rawScript
        } else {
            prompt = rawPrompt
        }
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "active"
        schedule = try c.decodeIfPresent(AutomationSchedule.self, forKey: .schedule)
        silentWhenIdle = try c.decodeIfPresent(Bool.self, forKey: .silentWhenIdle) ?? false
        let nextRun = try c.decodeIfPresent(String.self, forKey: .nextRunAt)
        let nextFire = try c.decodeIfPresent(String.self, forKey: .nextFireAt)
        nextRunAt = nextRun ?? nextFire
        let lastRun = try c.decodeIfPresent(String.self, forKey: .lastRunAt)
        let lastFire = try c.decodeIfPresent(String.self, forKey: .lastFiredAt)
        lastRunAt = lastRun ?? lastFire
        lastRunStatus = try c.decodeIfPresent(String.self, forKey: .lastRunStatus)
        workspaceJid = try c.decodeIfPresent(String.self, forKey: .workspaceJid)
        revision = try c.decodeIfPresent(Int.self, forKey: .revision)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(prompt, forKey: .prompt)
        try c.encode(status, forKey: .status)
        try c.encodeIfPresent(schedule, forKey: .schedule)
        try c.encode(silentWhenIdle, forKey: .silentWhenIdle)
        try c.encodeIfPresent(nextRunAt, forKey: .nextRunAt)
        try c.encodeIfPresent(lastRunAt, forKey: .lastRunAt)
        try c.encodeIfPresent(lastRunStatus, forKey: .lastRunStatus)
        try c.encodeIfPresent(workspaceJid, forKey: .workspaceJid)
        try c.encodeIfPresent(revision, forKey: .revision)
    }
}

public struct AutomationRunRecord: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let status: String
    public let startedAt: String?
    public let finishedAt: String?
    public let summary: String?
    public let silenced: Bool

    public init(
        id: String,
        status: String,
        startedAt: String? = nil,
        finishedAt: String? = nil,
        summary: String? = nil,
        silenced: Bool = false
    ) {
        self.id = id
        self.status = status
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.summary = summary
        self.silenced = silenced
    }

    enum CodingKeys: String, CodingKey {
        case id, status, startedAt, firedAt, createdAt, finishedAt, summary, resultText, error, silenced
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "completed"
        let started = try c.decodeIfPresent(String.self, forKey: .startedAt)
        let fired = try c.decodeIfPresent(String.self, forKey: .firedAt)
        let created = try c.decodeIfPresent(String.self, forKey: .createdAt)
        startedAt = started ?? fired ?? created
        finishedAt = try c.decodeIfPresent(String.self, forKey: .finishedAt)
        let rawSummary = try c.decodeIfPresent(String.self, forKey: .summary)
        let resultText = try c.decodeIfPresent(String.self, forKey: .resultText)
        let errText = try c.decodeIfPresent(String.self, forKey: .error)
        summary = rawSummary ?? resultText ?? errText
        silenced = try c.decodeIfPresent(Bool.self, forKey: .silenced) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(status, forKey: .status)
        try c.encodeIfPresent(startedAt, forKey: .startedAt)
        try c.encodeIfPresent(finishedAt, forKey: .finishedAt)
        try c.encodeIfPresent(summary, forKey: .summary)
        try c.encode(silenced, forKey: .silenced)
    }
}

public struct WorkItem: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let title: String
    public let status: String
    public let workspaceName: String?
    public let summary: String?
    public let updatedAt: String?

    public init(
        id: String,
        title: String,
        status: String,
        workspaceName: String? = nil,
        summary: String? = nil,
        updatedAt: String? = nil
    ) {
        self.id = id
        self.title = title
        self.status = status
        self.workspaceName = workspaceName
        self.summary = summary
        self.updatedAt = updatedAt
    }
}

// MARK: - Workspace Memory (/api/memory)

public enum MemoryKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case fact
    case decision
    case lesson
    case openLoop = "open_loop"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .fact: return "事实"
        case .decision: return "决策"
        case .lesson: return "经验"
        case .openLoop: return "待办"
        }
    }
}

public struct WorkspaceMemoryItem: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let kind: MemoryKind
    public let title: String
    public let content: String
    public let revision: Int
    public let confidence: Double?
    public let importance: Double?
    public let updatedAt: String?
    public let status: String?

    public init(
        id: String,
        kind: MemoryKind,
        title: String,
        content: String,
        revision: Int = 1,
        confidence: Double? = nil,
        importance: Double? = nil,
        updatedAt: String? = nil,
        status: String? = "active"
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.content = content
        self.revision = revision
        self.confidence = confidence
        self.importance = importance
        self.updatedAt = updatedAt
        self.status = status
    }

    enum CodingKeys: String, CodingKey {
        case id, kind, title, content, revision, confidence, importance, status
        case updatedAt = "updated_at"
        case updatedAtCamel = "updatedAt"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kind = (try? c.decode(MemoryKind.self, forKey: .kind)) ?? .fact
        title = try c.decode(String.self, forKey: .title)
        content = try c.decodeIfPresent(String.self, forKey: .content) ?? ""
        revision = try c.decodeIfPresent(Int.self, forKey: .revision) ?? 1
        confidence = try c.decodeIfPresent(Double.self, forKey: .confidence)
        importance = try c.decodeIfPresent(Double.self, forKey: .importance)
        let camel = try c.decodeIfPresent(String.self, forKey: .updatedAtCamel)
        let snake = try c.decodeIfPresent(String.self, forKey: .updatedAt)
        updatedAt = camel ?? snake
        status = try c.decodeIfPresent(String.self, forKey: .status)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(kind, forKey: .kind)
        try c.encode(title, forKey: .title)
        try c.encode(content, forKey: .content)
        try c.encode(revision, forKey: .revision)
        try c.encodeIfPresent(confidence, forKey: .confidence)
        try c.encodeIfPresent(importance, forKey: .importance)
        try c.encodeIfPresent(updatedAt, forKey: .updatedAt)
        try c.encodeIfPresent(status, forKey: .status)
    }
}

// MARK: - Capabilities: Skills, MCP Servers, Plugins, Channels

public struct SkillItem: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let description: String?
    public let source: String?
    public let enabled: Bool

    public init(id: String, name: String, description: String? = nil, source: String? = "user", enabled: Bool = true) {
        self.id = id
        self.name = name
        self.description = description
        self.source = source
        self.enabled = enabled
    }
}

public struct McpServerItem: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let transport: String?
    public let status: String?
    public let enabled: Bool
    public let toolCount: Int?

    public init(
        id: String,
        name: String,
        transport: String? = "stdio",
        status: String? = "connected",
        enabled: Bool = true,
        toolCount: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.transport = transport
        self.status = status
        self.enabled = enabled
        self.toolCount = toolCount
    }
}

public struct PluginItem: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let marketplace: String?
    public let description: String?
    public let enabled: Bool

    public init(id: String, name: String, marketplace: String? = nil, description: String? = nil, enabled: Bool = true) {
        self.id = id
        self.name = name
        self.marketplace = marketplace
        self.description = description
        self.enabled = enabled
    }
}

public struct ChannelAccountItem: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let provider: String
    public let name: String
    public let status: String
    public let enabled: Bool
    public let pairedCount: Int

    public init(
        id: String,
        provider: String,
        name: String,
        status: String = "connected",
        enabled: Bool = true,
        pairedCount: Int = 0
    ) {
        self.id = id
        self.provider = provider
        self.name = name
        self.status = status
        self.enabled = enabled
        self.pairedCount = pairedCount
    }
}

// MARK: - Observability: Usage, Billing, Monitor

public struct UsageModelStat: Codable, Sendable, Identifiable, Equatable {
    public var id: String { model }
    public let model: String
    public let inputTokens: Int
    public let outputTokens: Int
    public let costUSD: Double?

    public var totalTokens: Int { inputTokens + outputTokens }

    public init(model: String, inputTokens: Int, outputTokens: Int, costUSD: Double? = nil) {
        self.model = model
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.costUSD = costUSD
    }
}

public struct UsageSummary: Codable, Sendable, Equatable {
    public let totalTokens: Int
    public let totalRequests: Int
    public let cacheHitRate: Double?
    public let estimatedCostUSD: Double?
    public let byModel: [UsageModelStat]

    public init(
        totalTokens: Int,
        totalRequests: Int,
        cacheHitRate: Double? = nil,
        estimatedCostUSD: Double? = nil,
        byModel: [UsageModelStat] = []
    ) {
        self.totalTokens = totalTokens
        self.totalRequests = totalRequests
        self.cacheHitRate = cacheHitRate
        self.estimatedCostUSD = estimatedCostUSD
        self.byModel = byModel
    }
}

public struct BillingBalance: Codable, Sendable, Equatable {
    public let planName: String
    public let balanceDisplay: String
    public let quotaUsedRatio: Double
    public let autoRenew: Bool

    public init(planName: String, balanceDisplay: String, quotaUsedRatio: Double, autoRenew: Bool = true) {
        self.planName = planName
        self.balanceDisplay = balanceDisplay
        self.quotaUsedRatio = quotaUsedRatio
        self.autoRenew = autoRenew
    }
}

public struct MonitorSystemStatus: Codable, Sendable, Equatable {
    public let healthy: Bool
    public let version: String
    public let activeSessions: Int
    public let activeContainers: Int
    public let uptimeDisplay: String

    public init(
        healthy: Bool,
        version: String,
        activeSessions: Int,
        activeContainers: Int,
        uptimeDisplay: String
    ) {
        self.healthy = healthy
        self.version = version
        self.activeSessions = activeSessions
        self.activeContainers = activeContainers
        self.uptimeDisplay = uptimeDisplay
    }
}

// MARK: - Model Selection

public struct ModelOptionItem: Codable, Sendable, Identifiable, Equatable {
    public var id: String { "\(modelConfigId ?? provider ?? "default"):\(model)" }
    public let modelConfigId: String?
    public let model: String
    public let displayName: String
    public let provider: String?
    public let efforts: [String]
    public let defaultEffort: String?
    public let usable: Bool

    public init(
        model: String,
        displayName: String,
        provider: String? = nil,
        modelConfigId: String? = nil,
        efforts: [String] = [],
        defaultEffort: String? = nil,
        usable: Bool = true
    ) {
        self.modelConfigId = modelConfigId
        self.model = model
        self.displayName = displayName
        self.provider = provider
        self.efforts = efforts
        self.defaultEffort = defaultEffort
        self.usable = usable
    }
}

public struct SessionModelSelectionState: Sendable, Equatable {
    public let selectedModelConfigId: String?
    public let selectedModel: String?
    public let selectedEffort: String?
    public let defaultModelConfigId: String?
    public let defaultModel: String?
    public let defaultEffort: String?
    public let options: [ModelOptionItem]

    public var effectiveModelConfigId: String? { selectedModelConfigId ?? defaultModelConfigId }
    public var effectiveModel: String? { selectedModel ?? defaultModel }
    public var effectiveEffort: String? { selectedEffort ?? defaultEffort }
    public var isCustomSelection: Bool { selectedModelConfigId != nil }

    public init(
        selectedModelConfigId: String?,
        selectedModel: String?,
        selectedEffort: String?,
        defaultModelConfigId: String?,
        defaultModel: String?,
        defaultEffort: String?,
        options: [ModelOptionItem]
    ) {
        self.selectedModelConfigId = selectedModelConfigId
        self.selectedModel = selectedModel
        self.selectedEffort = selectedEffort
        self.defaultModelConfigId = defaultModelConfigId
        self.defaultModel = defaultModel
        self.defaultEffort = defaultEffort
        self.options = options
    }
}
