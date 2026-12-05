import Foundation

// MARK: - Auth & User

public struct AuthStatusResponse: Codable, Sendable {
    public let initialized: Bool
    public let deploymentMode: String?
    public let deploymentModeSource: String?
}

public struct UserPublic: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let username: String
    public let displayName: String?
    public let role: String
    public let status: String
    public let avatarEmoji: String?
    public let avatarColor: String?
    public let avatarURL: String?

    enum CodingKeys: String, CodingKey {
        case id, username, role, status
        case displayName = "display_name"
        case avatarEmoji = "avatar_emoji"
        case avatarColor = "avatar_color"
        case avatarURL = "avatar_url"
    }

    public init(
        id: String,
        username: String,
        displayName: String? = nil,
        role: String = "admin",
        status: String = "active",
        avatarEmoji: String? = nil,
        avatarColor: String? = nil,
        avatarURL: String? = nil
    ) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.role = role
        self.status = status
        self.avatarEmoji = avatarEmoji
        self.avatarColor = avatarColor
        self.avatarURL = avatarURL
    }
}

public enum LoginOutcome: Sendable {
    case authenticated(user: UserPublic, sessionToken: String)
    case mfaRequired(challenge: String)
}

public struct MeResponse: Codable, Sendable {
    public let user: UserPublic
    public let deploymentMode: String?
}

// MARK: - Workspaces & Sessions

public struct WorkspaceGroup: Codable, Sendable, Identifiable, Hashable {
    public var id: String { jid }
    public let jid: String
    public let name: String
    public let folder: String
    public let addedAt: String?
    public let interactionMode: String?
    public let workMode: String?
    public let kind: String?
    public let isHome: Bool?
    public let isMyHome: Bool?
    public let executionMode: String?
    public let agentProfileName: String?
    public let agentProfileAvatarEmoji: String?
    public let pinnedAt: String?
    public let lastMessageTime: String?
    public let readOnly: Bool?

    public init(
        jid: String,
        name: String,
        folder: String,
        addedAt: String? = nil,
        interactionMode: String? = "assistant",
        workMode: String? = "single",
        kind: String? = "web",
        isHome: Bool? = false,
        isMyHome: Bool? = false,
        executionMode: String? = "host",
        agentProfileName: String? = nil,
        agentProfileAvatarEmoji: String? = nil,
        pinnedAt: String? = nil,
        lastMessageTime: String? = nil,
        readOnly: Bool? = false
    ) {
        self.jid = jid
        self.name = name
        self.folder = folder
        self.addedAt = addedAt
        self.interactionMode = interactionMode
        self.workMode = workMode
        self.kind = kind
        self.isHome = isHome
        self.isMyHome = isMyHome
        self.executionMode = executionMode
        self.agentProfileName = agentProfileName
        self.agentProfileAvatarEmoji = agentProfileAvatarEmoji
        self.pinnedAt = pinnedAt
        self.lastMessageTime = lastMessageTime
        self.readOnly = readOnly
    }
}

public struct SessionInfo: Codable, Sendable, Identifiable, Hashable {
    public let id: String
    public let name: String
    public let kind: String?
    public let status: String?
    public let createdAt: String
    public let lastActiveAt: String?
    public let pinnedAt: String?
    public let lastMessagePreview: String?
    public let sourceKind: String?

    enum CodingKeys: String, CodingKey {
        case id, name, kind, status
        case createdAt = "created_at"
        case lastActiveAt = "last_active_at"
        case pinnedAt = "pinned_at"
        case lastMessagePreview = "last_message_preview"
        case latestMessage = "latest_message"
        case sourceKind = "source_kind"
    }

    private struct LatestMessagePayload: Decodable {
        let content: String?
        let timestamp: String?
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        kind = try c.decodeIfPresent(String.self, forKey: .kind)
        status = try c.decodeIfPresent(String.self, forKey: .status)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        let latest = try c.decodeIfPresent(LatestMessagePayload.self, forKey: .latestMessage)
        lastActiveAt = try c.decodeIfPresent(String.self, forKey: .lastActiveAt) ?? latest?.timestamp
        pinnedAt = try c.decodeIfPresent(String.self, forKey: .pinnedAt)
        lastMessagePreview = try c.decodeIfPresent(String.self, forKey: .lastMessagePreview) ?? latest?.content
        sourceKind = try c.decodeIfPresent(String.self, forKey: .sourceKind)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(kind, forKey: .kind)
        try c.encodeIfPresent(status, forKey: .status)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encodeIfPresent(lastActiveAt, forKey: .lastActiveAt)
        try c.encodeIfPresent(pinnedAt, forKey: .pinnedAt)
        try c.encodeIfPresent(lastMessagePreview, forKey: .lastMessagePreview)
        try c.encodeIfPresent(sourceKind, forKey: .sourceKind)
    }

    public init(
        id: String,
        name: String,
        kind: String? = "conversation",
        status: String? = "idle",
        createdAt: String,
        lastActiveAt: String? = nil,
        pinnedAt: String? = nil,
        lastMessagePreview: String? = nil,
        sourceKind: String? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.status = status
        self.createdAt = createdAt
        self.lastActiveAt = lastActiveAt
        self.pinnedAt = pinnedAt
        self.lastMessagePreview = lastMessagePreview
        self.sourceKind = sourceKind
    }

    public var isPinned: Bool {
        guard let pinnedAt else { return false }
        return !pinnedAt.isEmpty
    }

    public var isRunning: Bool {
        status == "running"
    }
}

// MARK: - Messages & Context

public struct ChatMessage: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let chatJid: String
    public let sender: String
    public let senderName: String
    public let content: String
    public let timestamp: String
    public let isFromMe: Bool
    public let turnId: String?
    public let hasTrace: Bool?
    public let deliveryStatus: String?
    public let deliveryMode: String?
    public let sourceKind: String?
    public let steps: [StreamingStep]?

    enum CodingKeys: String, CodingKey {
        case id, sender, content, timestamp, steps
        case chatJid = "chat_jid"
        case senderName = "sender_name"
        case isFromMe = "is_from_me"
        case turnId = "turn_id"
        case hasTrace = "has_trace"
        case deliveryStatus = "delivery_status"
        case deliveryMode = "delivery_mode"
        case sourceKind = "source_kind"
    }

    public init(
        id: String,
        chatJid: String,
        sender: String,
        senderName: String,
        content: String,
        timestamp: String,
        isFromMe: Bool,
        turnId: String? = nil,
        hasTrace: Bool? = nil,
        deliveryStatus: String? = nil,
        deliveryMode: String? = nil,
        sourceKind: String? = nil,
        steps: [StreamingStep]? = nil
    ) {
        self.id = id
        self.chatJid = chatJid
        self.sender = sender
        self.senderName = senderName
        self.content = content
        self.timestamp = timestamp
        self.isFromMe = isFromMe
        self.turnId = turnId
        self.hasTrace = hasTrace
        self.deliveryStatus = deliveryStatus
        self.deliveryMode = deliveryMode
        self.sourceKind = sourceKind
        self.steps = steps
    }
}

public enum FollowUpMode: String, Codable, Sendable {
    case queue
    case steer
}

public struct MessageCreateResponse: Codable, Sendable {
    public let success: Bool?
    public let messageId: String?
    public let timestamp: String?
    public let disposition: String?
    public let runId: String?
    public let deduplicated: Bool?
    public let cleared: Bool?
}

public struct ContextUsage: Codable, Sendable, Equatable {
    public let usedTokens: Int?
    public let contextWindow: Int?
    public let percentage: Double?

    public init(usedTokens: Int? = nil, contextWindow: Int? = nil, percentage: Double? = nil) {
        self.usedTokens = usedTokens
        self.contextWindow = contextWindow
        self.percentage = percentage
    }
}

public struct WorkspaceFileEntry: Codable, Sendable, Identifiable, Equatable {
    public var id: String { path }
    public let name: String
    public let path: String
    public let type: String
    public let size: Int?
    public let modifiedAt: String?

    public var isDirectory: Bool { type == "directory" }

    public init(
        name: String,
        path: String,
        type: String,
        size: Int? = nil,
        modifiedAt: String? = nil
    ) {
        self.name = name
        self.path = path
        self.type = type
        self.size = size
        self.modifiedAt = modifiedAt
    }
}

public struct SessionModelSummary: Sendable, Equatable {
    public let modelConfigId: String?
    public let connectionName: String?
    public let model: String
    public let effort: String?
    public let isCustomSelection: Bool

    public init(
        modelConfigId: String? = nil,
        connectionName: String?,
        model: String,
        effort: String? = nil,
        isCustomSelection: Bool = false
    ) {
        self.modelConfigId = modelConfigId
        self.connectionName = connectionName
        self.model = model
        self.effort = effort
        self.isCustomSelection = isCustomSelection
    }
}

// MARK: - Helpers

public enum SessionAddress {
    public static func runtimeJid(workspaceJid: String, sessionId: String) -> String {
        "\(workspaceJid)#agent:\(sessionId)"
    }

    public static func split(_ runtimeJid: String) -> (workspaceJid: String, sessionId: String?) {
        guard let range = runtimeJid.range(of: "#agent:") else {
            return (runtimeJid, nil)
        }
        let workspace = String(runtimeJid[..<range.lowerBound])
        let session = String(runtimeJid[range.upperBound...])
        return (workspace, session.isEmpty ? nil : session)
    }
}
