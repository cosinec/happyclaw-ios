import Foundation
import Observation
import SwiftUI
import HappyClawCore
import HappyClawKit

@MainActor
@Observable
public final class AppStore {
    public enum ConnectionState: Equatable {
        case signedOut
        case authenticating
        case connected(demo: Bool)
    }

    // MARK: - Appearance & Navigation

    public var appearance: AppearancePreferences {
        didSet { saveAppearance() }
    }
    public var selectedTab: AppTab = .chat
    public var platformPath: [PlatformDestination] = []

    // MARK: - Auth & Connection

    public var connectionState: ConnectionState = .signedOut
    public var serverURLString: String = ""
    public var currentUser: UserPublic?
    public var mfaChallenge: String?
    public var authError: String?
    public var wsConnected: Bool = false

    // MARK: - Workspaces, Sessions & Chat

    public var workspaces: [WorkspaceGroup] = []
    public var sessionsByWorkspace: [String: [SessionInfo]] = [:]
    public var expandedWorkspaces: Set<String> = []
    public var selectedWorkspaceJid: String?
    public var selectedSessionId: String?

    public var messagesBySessionKey: [String: [ChatMessage]] = [:]
    public var hasMoreMessagesBySessionKey: [String: Bool] = [:]
    public var isLoadingOlderMessages: Bool = false
    public var reducerBySessionKey: [String: StreamTurnReducer] = [:]
    public var contextUsageBySessionKey: [String: ContextUsage] = [:]
    public var filesByWorkspace: [String: [WorkspaceFileEntry]] = [:]
    public var modelOptionsByWorkspace: [String: [ModelOptionItem]] = [:]
    public var modelSummaryBySessionKey: [String: SessionModelSummary] = [:]

    public var composerText: String = ""
    public var composerFollowUpMode: FollowUpMode = .queue
    public var isSending: Bool = false
    public var chatError: String?
    public var inspectorPresented: Bool = false

    // MARK: - Full Platform Domains (1:1 with HappyClaw Web)

    public var agentProfiles: [AgentProfile] = []
    public var automations: [AutomationItem] = []
    public var automationRunsById: [String: [AutomationRunRecord]] = [:]
    public var workItems: [WorkItem] = []
    public var memoryItems: [WorkspaceMemoryItem] = []
    public var skills: [SkillItem] = []
    public var mcpServers: [McpServerItem] = []
    public var plugins: [PluginItem] = []
    public var channelAccounts: [ChannelAccountItem] = []
    public var usageSummary: UsageSummary?
    public var billingBalance: BillingBalance?
    public var monitorStatus: MonitorSystemStatus?

    public var platformToast: String?
    public var isRefreshingDomain: Bool = false

    private let keychain: any CredentialStoring
    private let userDefaults: UserDefaults
    private let urlSession: URLSession
    private let enableWebSocket: Bool
    private var apiClient: HappyClawAPIClient?
    private var wsClient: HappyClawWebSocketClient?
    private var wsListenerTask: Task<Void, Never>?
    private var syntheticReplyIdBySessionKey: [String: String] = [:]
    private var unmatchedAssistantMessageIdBySessionKey: [String: String] = [:]
    private static let appearanceDefaultsKey = "happyclaw.ios.appearance.v1"

    public init(
        keychain: any CredentialStoring = KeychainStore(),
        userDefaults: UserDefaults = .standard,
        urlSession: URLSession = .shared,
        autoRestore: Bool = true,
        enableWebSocket: Bool = true
    ) {
        self.keychain = keychain
        self.userDefaults = userDefaults
        self.urlSession = urlSession
        self.enableWebSocket = enableWebSocket
        self.appearance = Self.loadAppearance(from: userDefaults)
        if autoRestore {
            if ProcessInfo.processInfo.arguments.contains("--demo") {
                enterDemoMode()
            } else {
                restoreSavedSession()
            }
        }
    }

    // MARK: - Derived State

    public var isDemoMode: Bool {
        if case .connected(demo: true) = connectionState { return true }
        return false
    }

    public var selectedWorkspace: WorkspaceGroup? {
        workspaces.first { $0.jid == selectedWorkspaceJid }
    }

    public var selectedSession: SessionInfo? {
        guard let wsJid = selectedWorkspaceJid, let sid = selectedSessionId else { return nil }
        return sessionsByWorkspace[wsJid]?.first { $0.id == sid }
    }

    public var activeSessionKey: String? {
        guard let wsJid = selectedWorkspaceJid, let sid = selectedSessionId else { return nil }
        return SessionAddress.runtimeJid(workspaceJid: wsJid, sessionId: sid)
    }

    public var activeMessages: [ChatMessage] {
        guard let key = activeSessionKey else { return [] }
        return messagesBySessionKey[key] ?? []
    }

    public var activeHasMoreMessages: Bool {
        guard let key = activeSessionKey else { return false }
        return hasMoreMessagesBySessionKey[key] ?? false
    }

    public var activeReducer: StreamTurnReducer {
        guard let key = activeSessionKey else { return StreamTurnReducer() }
        return reducerBySessionKey[key] ?? StreamTurnReducer()
    }

    public var activeContextUsage: ContextUsage? {
        guard let key = activeSessionKey else { return nil }
        return contextUsageBySessionKey[key]
    }

    public var activeModelSummary: SessionModelSummary {
        let fallback = isDemoMode
            ? SessionModelSummary(connectionName: "默认连接", model: "claude-opus-4-6", effort: "high")
            : SessionModelSummary(connectionName: "默认连接", model: "默认模型", effort: nil)
        guard let key = activeSessionKey else {
            return fallback
        }
        return modelSummaryBySessionKey[key] ?? fallback
    }

    public var activeModelOptions: [ModelOptionItem] {
        guard let wsJid = selectedWorkspaceJid else {
            return isDemoMode ? HappyClawFixtures.modelOptions : []
        }
        let list = modelOptionsByWorkspace[wsJid] ?? []
        if list.isEmpty, isDemoMode {
            return HappyClawFixtures.modelOptions
        }
        return list
    }

    public var activeFiles: [WorkspaceFileEntry] {
        guard let wsJid = selectedWorkspaceJid else { return [] }
        return filesByWorkspace[wsJid] ?? []
    }

    // MARK: - Persistence

    private static func loadAppearance(from defaults: UserDefaults) -> AppearancePreferences {
        guard let data = defaults.data(forKey: appearanceDefaultsKey),
              let decoded = try? JSONDecoder().decode(AppearancePreferences.self, from: data)
        else {
            return AppearancePreferences()
        }
        return decoded
    }

    private func saveAppearance() {
        if let data = try? JSONEncoder().encode(appearance) {
            userDefaults.set(data, forKey: Self.appearanceDefaultsKey)
        }
    }

    public func openPlatformDestination(_ destination: PlatformDestination) {
        selectedTab = .platform
        if platformPath.last != destination {
            platformPath.append(destination)
        }
    }

    // MARK: - Auth Lifecycle

    public func restoreSavedSession() {
        Task {
            await restoreSavedSessionNow()
        }
    }

    public func restoreSavedSessionNow() async {
        guard let creds = keychain.load(), let url = URL(string: creds.serverURL) else { return }
        serverURLString = creds.serverURL
        authError = nil
        let client = HappyClawAPIClient(baseURL: url, sessionToken: creds.sessionToken, session: urlSession)
        apiClient = client
        connectionState = .authenticating

        do {
            let me = try await client.me()
            currentUser = me.user
            connectionState = .connected(demo: false)
            await bootstrapConnectedState(baseURL: url, token: creds.sessionToken)
        } catch HappyClawAPIError.unauthorized {
            keychain.clear()
            apiClient = nil
            connectionState = .signedOut
            authError = "上次登录会话已过期，请重新登录。"
        } catch {
            apiClient = nil
            connectionState = .signedOut
            authError = error.localizedDescription
        }
    }

    public func signIn(serverURL rawURL: String, username: String, password: String) async {
        authError = nil
        let normalized = normalizeServerURL(rawURL)
        guard let url = URL(string: normalized), url.scheme == "http" || url.scheme == "https", url.host != nil else {
            authError = HappyClawAPIError.invalidBaseURL.errorDescription
            return
        }

        serverURLString = normalized
        connectionState = .authenticating
        let client = HappyClawAPIClient(baseURL: url, session: urlSession)
        apiClient = client

        do {
            let outcome = try await client.login(username: username.trimmingCharacters(in: .whitespaces), password: password)
            switch outcome {
            case let .mfaRequired(challenge):
                mfaChallenge = challenge
                connectionState = .signedOut
            case let .authenticated(user, token):
                try? keychain.save(ServerCredentials(serverURL: normalized, username: user.username, sessionToken: token))
                currentUser = user
                mfaChallenge = nil
                connectionState = .connected(demo: false)
                await bootstrapConnectedState(baseURL: url, token: token)
            }
        } catch {
            connectionState = .signedOut
            authError = error.localizedDescription
        }
    }

    public func submitTwoFactor(code: String) async {
        guard let challenge = mfaChallenge, let client = apiClient, let url = URL(string: serverURLString) else { return }
        authError = nil
        connectionState = .authenticating
        do {
            let (user, token) = try await client.verifyTwoFactor(challenge: challenge, code: code.trimmingCharacters(in: .whitespaces))
            try? keychain.save(ServerCredentials(serverURL: serverURLString, username: user.username, sessionToken: token))
            currentUser = user
            mfaChallenge = nil
            connectionState = .connected(demo: false)
            await bootstrapConnectedState(baseURL: url, token: token)
        } catch {
            connectionState = .signedOut
            authError = error.localizedDescription
        }
    }

    public func signOut() async {
        let wasDemo = isDemoMode
        wsListenerTask?.cancel()
        wsListenerTask = nil
        if let ws = wsClient {
            await ws.disconnect()
        }
        wsClient = nil

        if !wasDemo, let client = apiClient {
            try? await client.logout()
        }
        if !wasDemo {
            keychain.clear()
        }
        apiClient = nil
        currentUser = nil
        mfaChallenge = nil
        authError = nil
        chatError = nil
        workspaces = []
        sessionsByWorkspace = [:]
        expandedWorkspaces = []
        messagesBySessionKey = [:]
        hasMoreMessagesBySessionKey = [:]
        isLoadingOlderMessages = false
        reducerBySessionKey = [:]
        contextUsageBySessionKey = [:]
        filesByWorkspace = [:]
        modelOptionsByWorkspace = [:]
        modelSummaryBySessionKey = [:]
        syntheticReplyIdBySessionKey = [:]
        unmatchedAssistantMessageIdBySessionKey = [:]
        composerText = ""
        inspectorPresented = false
        agentProfiles = []
        automations = []
        automationRunsById = [:]
        workItems = []
        memoryItems = []
        skills = []
        mcpServers = []
        plugins = []
        channelAccounts = []
        usageSummary = nil
        billingBalance = nil
        monitorStatus = nil
        selectedWorkspaceJid = nil
        selectedSessionId = nil
        platformPath = []
        wsConnected = false
        connectionState = .signedOut
    }

    private func bootstrapConnectedState(baseURL: URL, token: String) async {
        await refreshWorkspaces()
        if enableWebSocket {
            startWebSocket(baseURL: baseURL, token: token)
        }
        await refreshPlatformOverview()
    }

    // MARK: - Workspaces & Chat

    public func refreshWorkspaces() async {
        guard !isDemoMode, let client = apiClient else { return }
        do {
            let list = try await client.fetchWorkspaces()
            workspaces = list
            if expandedWorkspaces.isEmpty, let first = list.first {
                expandedWorkspaces.insert(first.jid)
            }
            let jids = list.map(\.jid)
            let fetchedSessions = await withTaskGroup(of: (String, [SessionInfo]?).self) { group in
                for jid in jids {
                    group.addTask {
                        let sessions = try? await client.fetchSessions(workspaceJid: jid)
                        return (jid, sessions)
                    }
                }
                var result: [String: [SessionInfo]] = [:]
                for await (jid, sessions) in group {
                    if let sessions {
                        result[jid] = sessions
                    }
                }
                return result
            }
            for (jid, sessions) in fetchedSessions {
                sessionsByWorkspace[jid] = sessions
            }
            if selectedWorkspaceJid == nil, let first = list.first {
                selectedWorkspaceJid = first.jid
                if let firstSession = sessionsByWorkspace[first.jid]?.first {
                    await selectSession(workspaceJid: first.jid, sessionId: firstSession.id)
                }
            }
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func createWorkspace(name: String, folder: String = "", executionMode: String = "host") async {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedFolder = folder.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        if isDemoMode {
            let effectiveFolder = trimmedFolder.isEmpty
                ? trimmedName.lowercased().replacingOccurrences(of: " ", with: "-")
                : trimmedFolder
            let ws = WorkspaceGroup(
                jid: "web:\(UUID().uuidString.prefix(8).lowercased())",
                name: trimmedName,
                folder: effectiveFolder,
                interactionMode: "assistant",
                workMode: executionMode,
                kind: "workspace",
                isHome: false,
                isMyHome: false,
                executionMode: executionMode,
                agentProfileName: "HappyClaw",
                agentProfileAvatarEmoji: "✦",
                lastMessageTime: ISO8601DateFormatter().string(from: Date())
            )
            workspaces.append(ws)
            expandedWorkspaces.insert(ws.jid)
            await createSession(in: ws.jid)
            showToast("已创建工作区「\(trimmedName)」")
            return
        }

        guard let client = apiClient else { return }
        do {
            let created = try await client.createWorkspace(
                name: trimmedName,
                folder: trimmedFolder.isEmpty ? nil : trimmedFolder,
                executionMode: executionMode
            )
            await refreshWorkspaces()
            expandedWorkspaces.insert(created.jid)
            showToast("已创建工作区「\(created.name)」")
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func deleteWorkspace(jid: String) async {
        if isDemoMode {
            workspaces.removeAll { $0.jid == jid }
            sessionsByWorkspace.removeValue(forKey: jid)
            if selectedWorkspaceJid == jid {
                selectedWorkspaceJid = workspaces.first?.jid
                selectedSessionId = selectedWorkspaceJid.flatMap { sessionsByWorkspace[$0]?.first?.id }
            }
            showToast("已删除工作区")
            return
        }
        guard let client = apiClient else { return }
        do {
            try await client.deleteWorkspace(jid: jid)
            if selectedWorkspaceJid == jid {
                selectedWorkspaceJid = nil
                selectedSessionId = nil
            }
            await refreshWorkspaces()
            showToast("已删除工作区")
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func refreshSessions(workspaceJid: String) async {
        guard !isDemoMode, let client = apiClient else { return }
        do {
            let sessions = try await client.fetchSessions(workspaceJid: workspaceJid)
            sessionsByWorkspace[workspaceJid] = sessions
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func selectSession(workspaceJid: String, sessionId: String, switchToChat: Bool = false) async {
        let workspaceChanged = selectedWorkspaceJid != workspaceJid
        selectedWorkspaceJid = workspaceJid
        selectedSessionId = sessionId
        expandedWorkspaces.insert(workspaceJid)
        chatError = nil
        if switchToChat {
            selectedTab = .chat
        }

        guard !isDemoMode, let client = apiClient else { return }
        let key = SessionAddress.runtimeJid(workspaceJid: workspaceJid, sessionId: sessionId)
        async let pageTask = client.fetchMessagesPage(workspaceJid: workspaceJid, sessionId: sessionId)
        async let ctxTask = try? client.fetchContextUsage(workspaceJid: workspaceJid, sessionId: sessionId)
        async let filesTask = try? client.fetchFiles(workspaceJid: workspaceJid, sessionId: sessionId)
        async let selectionTask = try? client.fetchModelSelection(workspaceJid: workspaceJid, sessionId: sessionId)
        async let memoryTask: [WorkspaceMemoryItem]? = workspaceChanged
            ? (try? await client.fetchMemoryItems(workspaceJid: workspaceJid))
            : nil

        do {
            let page = try await pageTask
            messagesBySessionKey[key] = page.messages
            hasMoreMessagesBySessionKey[key] = page.hasMore
        } catch {
            chatError = error.localizedDescription
        }
        if let usage = await ctxTask {
            contextUsageBySessionKey[key] = usage
        }
        if let files = await filesTask {
            filesByWorkspace[workspaceJid] = files
        }
        if let selection = await selectionTask {
            applyModelSelectionState(selection, workspaceJid: workspaceJid, sessionKey: key)
        }
        if workspaceChanged, let memories = await memoryTask {
            memoryItems = memories
        }
    }

    public func loadOlderMessages() async {
        guard !isDemoMode,
              !isLoadingOlderMessages,
              let client = apiClient,
              let wsJid = selectedWorkspaceJid,
              let sid = selectedSessionId,
              let key = activeSessionKey,
              hasMoreMessagesBySessionKey[key] == true,
              let oldest = messagesBySessionKey[key]?.first
        else { return }

        isLoadingOlderMessages = true
        defer { isLoadingOlderMessages = false }

        do {
            let page = try await client.fetchMessagesPage(
                workspaceJid: wsJid,
                sessionId: sid,
                limit: 50,
                before: oldest.timestamp
            )
            let existing = messagesBySessionKey[key] ?? []
            let existingIds = Set(existing.map(\.id))
            let older = page.messages.filter { !existingIds.contains($0.id) }
            messagesBySessionKey[key] = older + existing
            hasMoreMessagesBySessionKey[key] = page.hasMore && !older.isEmpty
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func createSession(in workspaceJid: String, name: String? = nil) async {
        if isDemoMode {
            let id = "demo-\(UUID().uuidString.prefix(6).lowercased())"
            let now = ISO8601DateFormatter().string(from: Date())
            let newSession = SessionInfo(
                id: id,
                name: name?.isEmpty == false ? name! : "新会话",
                status: "idle",
                createdAt: now,
                lastActiveAt: now,
                lastMessagePreview: "等待输入…"
            )
            var list = sessionsByWorkspace[workspaceJid] ?? []
            list.insert(newSession, at: 0)
            sessionsByWorkspace[workspaceJid] = SessionOrdering.sort(list)
            selectedWorkspaceJid = workspaceJid
            selectedSessionId = id
            selectedTab = .chat
            return
        }

        guard let client = apiClient else { return }
        do {
            let session = try await client.createSession(workspaceJid: workspaceJid, name: name)
            await refreshSessions(workspaceJid: workspaceJid)
            await selectSession(workspaceJid: workspaceJid, sessionId: session.id, switchToChat: true)
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func deleteSession(workspaceJid: String, sessionId: String) async {
        if isDemoMode {
            sessionsByWorkspace[workspaceJid]?.removeAll { $0.id == sessionId }
            if selectedSessionId == sessionId {
                selectedSessionId = sessionsByWorkspace[workspaceJid]?.first?.id
            }
            showToast("已删除会话")
            return
        }
        guard let client = apiClient else { return }
        do {
            try await client.deleteSession(workspaceJid: workspaceJid, sessionId: sessionId)
            await refreshSessions(workspaceJid: workspaceJid)
            if selectedWorkspaceJid == workspaceJid && selectedSessionId == sessionId {
                if let next = sessionsByWorkspace[workspaceJid]?.first {
                    await selectSession(workspaceJid: workspaceJid, sessionId: next.id)
                } else {
                    selectedSessionId = nil
                }
            }
            showToast("已删除会话")
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func selectModel(_ option: ModelOptionItem, effort: String? = nil) async {
        guard let wsJid = selectedWorkspaceJid, let sid = selectedSessionId, let key = activeSessionKey else { return }
        let chosenEffort = effort ?? option.defaultEffort
        modelSummaryBySessionKey[key] = SessionModelSummary(
            modelConfigId: option.modelConfigId,
            connectionName: option.provider,
            model: option.model,
            effort: chosenEffort,
            isCustomSelection: true
        )
        guard !isDemoMode, let client = apiClient else {
            showToast("已切换至 \(option.displayName)")
            return
        }
        do {
            let updated = try await client.updateModelSelection(
                workspaceJid: wsJid,
                sessionId: sid,
                modelConfigId: option.modelConfigId,
                model: option.model,
                effort: chosenEffort
            )
            applyModelSelectionState(updated, workspaceJid: wsJid, sessionKey: key)
            showToast("已切换至 \(option.displayName)")
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func resetModelToDefault() async {
        guard let wsJid = selectedWorkspaceJid, let sid = selectedSessionId, let key = activeSessionKey else { return }
        if isDemoMode {
            modelSummaryBySessionKey[key] = SessionModelSummary(
                connectionName: "默认连接",
                model: "claude-opus-4-6",
                effort: "high",
                isCustomSelection: false
            )
            showToast("已恢复默认模型")
            return
        }
        guard let client = apiClient else { return }
        do {
            let updated = try await client.updateModelSelection(
                workspaceJid: wsJid,
                sessionId: sid,
                modelConfigId: nil,
                model: nil,
                effort: nil
            )
            applyModelSelectionState(updated, workspaceJid: wsJid, sessionKey: key)
            showToast("已恢复默认模型")
        } catch {
            chatError = error.localizedDescription
        }
    }

    private func applyModelSelectionState(
        _ state: SessionModelSelectionState,
        workspaceJid: String,
        sessionKey: String
    ) {
        if !state.options.isEmpty {
            modelOptionsByWorkspace[workspaceJid] = state.options
        }
        let effConfigId = state.effectiveModelConfigId
        let effModel = state.effectiveModel
        let matchedOption = state.options.first {
            (effConfigId == nil || $0.modelConfigId == effConfigId) && (effModel == nil || $0.model == effModel)
        } ?? state.options.first { $0.modelConfigId == effConfigId }
        if let model = effModel ?? matchedOption?.model {
            modelSummaryBySessionKey[sessionKey] = SessionModelSummary(
                modelConfigId: effConfigId ?? matchedOption?.modelConfigId,
                connectionName: matchedOption?.provider ?? "默认连接",
                model: model,
                effort: state.effectiveEffort ?? matchedOption?.defaultEffort,
                isCustomSelection: state.isCustomSelection
            )
        }
    }

    public func clearActiveHistory() async {
        guard let wsJid = selectedWorkspaceJid, let sid = selectedSessionId, let key = activeSessionKey else { return }
        if isDemoMode {
            messagesBySessionKey[key] = []
            reducerBySessionKey[key]?.reset()
            showToast("已重置当前会话上下文")
            return
        }
        guard let client = apiClient else { return }
        do {
            try await client.resetSession(workspaceJid: wsJid, sessionId: sid)
            messagesBySessionKey[key] = []
            reducerBySessionKey[key]?.reset()
            showToast("已重置当前会话上下文")
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func sendCurrentDraft(overrideText: String? = nil, mode: FollowUpMode? = nil) async {
        let text = (overrideText ?? composerText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let wsJid = selectedWorkspaceJid, let sid = selectedSessionId else { return }

        if overrideText == nil {
            composerText = ""
        }
        let key = SessionAddress.runtimeJid(workspaceJid: wsJid, sessionId: sid)

        if isDemoMode {
            await simulateDemoReply(sessionKey: key, prompt: text)
            return
        }

        guard let client = apiClient else { return }
        isSending = true
        chatError = nil
        defer { isSending = false }

        do {
            let response = try await client.sendMessage(
                workspaceJid: wsJid,
                sessionId: sid,
                content: text,
                followUpBehavior: mode ?? composerFollowUpMode
            )
            if response.cleared == true {
                messagesBySessionKey[key] = []
                reducerBySessionKey[key]?.reset()
                return
            }
            let optimistic = ChatMessage(
                id: response.messageId ?? UUID().uuidString,
                chatJid: key,
                sender: currentUser?.id ?? "me",
                senderName: currentUser?.displayName ?? currentUser?.username ?? "我",
                content: text,
                timestamp: response.timestamp ?? ISO8601DateFormatter().string(from: Date()),
                isFromMe: false
            )
            appendMessageIfNeeded(optimistic, to: key)
            if response.disposition == "started" {
                var reducer = reducerBySessionKey[key] ?? StreamTurnReducer()
                reducer.reset()
                reducer.start()
                reducerBySessionKey[key] = reducer
            }
        } catch {
            if overrideText == nil, composerText.isEmpty {
                composerText = text
            }
            chatError = error.localizedDescription
        }
    }

    public func stopActiveSession() async {
        guard let wsJid = selectedWorkspaceJid, let sid = selectedSessionId else { return }
        let key = SessionAddress.runtimeJid(workspaceJid: wsJid, sessionId: sid)
        if isDemoMode {
            reducerBySessionKey[key]?.finish()
            return
        }
        guard let client = apiClient else { return }
        do {
            try await client.stopSession(workspaceJid: wsJid, sessionId: sid)
            reducerBySessionKey[key]?.finish()
        } catch {
            chatError = error.localizedDescription
        }
    }

    // MARK: - Platform Domains Sync

    public func refreshPlatformOverview() async {
        guard !isDemoMode, let client = apiClient else { return }
        isRefreshingDomain = true
        defer { isRefreshingDomain = false }

        async let agentsTask = try? client.fetchAgentProfiles()
        async let autoTask = try? client.fetchAutomations()
        async let workTask = try? client.fetchWorkItems()
        async let skillsTask = try? client.fetchSkills()
        async let mcpTask = try? client.fetchMcpServers()
        async let pluginsTask = try? client.fetchPlugins()
        async let channelsTask = try? client.fetchChannelAccounts()
        async let usageTask = try? client.fetchUsageSummary()
        async let monitorTask = try? client.fetchMonitorStatus()

        if let v = await agentsTask { agentProfiles = v }
        if let v = await autoTask { automations = v }
        if let v = await workTask { workItems = v }
        if let v = await skillsTask { skills = v }
        if let v = await mcpTask { mcpServers = v }
        if let v = await pluginsTask { plugins = v }
        if let v = await channelsTask { channelAccounts = v }
        if let v = await usageTask { usageSummary = v }
        if let v = await monitorTask { monitorStatus = v }
        if let wsJid = selectedWorkspaceJid {
            await refreshMemory(workspaceJid: wsJid)
        }
    }

    public func refreshMemory(workspaceJid: String, query: String? = nil) async {
        if isDemoMode {
            if let q = query?.trimmingCharacters(in: .whitespacesAndNewlines), !q.isEmpty {
                memoryItems = HappyClawFixtures.memories.filter {
                    $0.title.localizedCaseInsensitiveContains(q) || $0.content.localizedCaseInsensitiveContains(q)
                }
            } else {
                memoryItems = HappyClawFixtures.memories
            }
            return
        }
        guard let client = apiClient else { return }
        if let items = try? await client.fetchMemoryItems(workspaceJid: workspaceJid, query: query) {
            memoryItems = items
        }
    }

    public func addMemory(kind: MemoryKind, title: String, content: String) async {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty, !trimmedContent.isEmpty else { return }

        if isDemoMode {
            let item = WorkspaceMemoryItem(
                id: "mem-\(UUID().uuidString.prefix(6))",
                kind: kind,
                title: trimmedTitle,
                content: trimmedContent,
                revision: 1,
                updatedAt: "2026-12-05"
            )
            memoryItems.insert(item, at: 0)
            showToast("已保存工作区记忆")
            return
        }

        guard let wsJid = selectedWorkspaceJid, let client = apiClient else { return }
        do {
            let item = try await client.createMemoryItem(workspaceJid: wsJid, kind: kind, title: trimmedTitle, content: trimmedContent)
            memoryItems.insert(item, at: 0)
            showToast("已保存工作区记忆")
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func forgetMemory(_ item: WorkspaceMemoryItem) async {
        if isDemoMode {
            memoryItems.removeAll { $0.id == item.id }
            showToast("已遗忘该条记忆")
            return
        }
        guard let wsJid = selectedWorkspaceJid, let client = apiClient else { return }
        do {
            try await client.forgetMemoryItem(
                workspaceJid: wsJid,
                itemId: item.id,
                expectedRevision: item.revision,
                reason: "User deleted from iOS app"
            )
            memoryItems.removeAll { $0.id == item.id }
            showToast("已遗忘该条记忆")
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func toggleAutomation(_ item: AutomationItem) async {
        let nextStatus = item.isActive ? "paused" : "active"
        let previousSnapshot = automations
        if let idx = automations.firstIndex(where: { $0.id == item.id }) {
            let old = automations[idx]
            automations[idx] = AutomationItem(
                id: old.id,
                name: old.name,
                prompt: old.prompt,
                status: nextStatus,
                schedule: old.schedule,
                silentWhenIdle: old.silentWhenIdle,
                nextRunAt: nextStatus == "active" ? "即将重新计算" : "已暂停",
                lastRunAt: old.lastRunAt,
                lastRunStatus: old.lastRunStatus,
                workspaceJid: old.workspaceJid,
                revision: old.revision
            )
        }
        guard !isDemoMode, let client = apiClient else {
            showToast(nextStatus == "active" ? "已恢复自动化「\(item.name)」" : "已暂停自动化「\(item.name)」")
            return
        }
        do {
            if item.isActive {
                try await client.pauseAutomation(id: item.id)
            } else {
                try await client.resumeAutomation(id: item.id)
            }
            if let fresh = try? await client.fetchAutomations() {
                automations = fresh
            }
            showToast(nextStatus == "active" ? "已恢复自动化「\(item.name)」" : "已暂停自动化「\(item.name)」")
        } catch {
            automations = previousSnapshot
            chatError = error.localizedDescription
        }
    }

    public func runAutomationNow(_ item: AutomationItem) async {
        if isDemoMode {
            let record = AutomationRunRecord(
                id: "run-\(UUID().uuidString.prefix(6))",
                status: "succeeded",
                startedAt: "刚刚",
                finishedAt: "刚刚",
                summary: "手动触发完成，所有检查项均通过。",
                silenced: false
            )
            var list = automationRunsById[item.id] ?? []
            list.insert(record, at: 0)
            automationRunsById[item.id] = list
            showToast("已立即触发「\(item.name)」")
            return
        }
        guard let client = apiClient else { return }
        do {
            try await client.runAutomationNow(id: item.id)
            showToast("已立即触发「\(item.name)」")
        } catch {
            chatError = error.localizedDescription
        }
    }

    public func toggleSkill(_ skill: SkillItem) async {
        let target = !skill.enabled
        let previous = skills
        if let idx = skills.firstIndex(where: { $0.id == skill.id }) {
            skills[idx] = SkillItem(id: skill.id, name: skill.name, description: skill.description, source: skill.source, enabled: target)
        }
        guard !isDemoMode, let client = apiClient else { return }
        do {
            try await client.toggleSkill(id: skill.id, enabled: target)
        } catch {
            skills = previous
            showToast("无法更改技能状态：\(error.localizedDescription)")
        }
    }

    public func toggleMcpServer(_ server: McpServerItem) async {
        let target = !server.enabled
        let previous = mcpServers
        if let idx = mcpServers.firstIndex(where: { $0.id == server.id }) {
            mcpServers[idx] = McpServerItem(
                id: server.id,
                name: server.name,
                transport: server.transport,
                status: target ? "connected" : "disabled",
                enabled: target,
                toolCount: server.toolCount
            )
        }
        guard !isDemoMode, let client = apiClient else { return }
        do {
            try await client.toggleMcpServer(id: server.id, enabled: target)
        } catch {
            mcpServers = previous
            showToast("无法更改 MCP 状态：\(error.localizedDescription)")
        }
    }

    public func showToast(_ text: String) {
        platformToast = text
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            if platformToast == text {
                platformToast = nil
            }
        }
    }

    // MARK: - WebSocket Stream

    private func startWebSocket(baseURL: URL, token: String) {
        wsListenerTask?.cancel()
        let ws = HappyClawWebSocketClient(baseURL: baseURL, sessionToken: token)
        wsClient = ws

        wsListenerTask = Task {
            let stream = await ws.events()
            for await event in stream {
                handleSocketEvent(event)
            }
        }
    }

    public func handleSocketEvent(_ event: HappyClawSocketEvent) {
        switch event {
        case .connected:
            wsConnected = true
        case .disconnected:
            wsConnected = false
        case let .newMessage(chatJid, message):
            if message.isFromMe {
                var reducer = reducerBySessionKey[chatJid] ?? StreamTurnReducer()
                let enriched: ChatMessage
                if message.steps == nil, !reducer.steps.isEmpty {
                    enriched = ChatMessage(
                        id: message.id,
                        chatJid: message.chatJid,
                        sender: message.sender,
                        senderName: message.senderName,
                        content: message.content,
                        timestamp: message.timestamp,
                        isFromMe: message.isFromMe,
                        turnId: message.turnId,
                        hasTrace: message.hasTrace,
                        deliveryStatus: message.deliveryStatus,
                        deliveryMode: message.deliveryMode,
                        sourceKind: message.sourceKind,
                        steps: reducer.steps
                    )
                } else {
                    enriched = message
                }
                reconcileIncomingMessage(enriched, in: chatJid)
                reducer.reset()
                reducerBySessionKey[chatJid] = reducer
            } else {
                reconcileIncomingMessage(message, in: chatJid)
            }
        case let .streamEvent(chatJid, payload):
            var reducer = reducerBySessionKey[chatJid] ?? StreamTurnReducer()
            reducer.apply(payload)
            reducerBySessionKey[chatJid] = reducer
        case let .runStarted(chatJid, _):
            var reducer = reducerBySessionKey[chatJid] ?? StreamTurnReducer()
            reducer.reset()
            reducer.start()
            reducerBySessionKey[chatJid] = reducer
        case let .agentReply(chatJid, text, runId):
            var reducer = reducerBySessionKey[chatJid] ?? StreamTurnReducer()
            reducer.finish()
            let finalText = text.isEmpty ? reducer.partialText : text
            if !finalText.isEmpty || !reducer.steps.isEmpty {
                reconcileAgentReply(
                    chatJid: chatJid,
                    text: finalText,
                    runId: runId,
                    steps: reducer.steps.isEmpty ? nil : reducer.steps
                )
            }
            reducer.reset()
            reducerBySessionKey[chatJid] = reducer
        case let .runFinished(chatJid, _):
            reducerBySessionKey[chatJid]?.finish()
            if !isDemoMode, let client = apiClient {
                let (wsJid, sid) = SessionAddress.split(chatJid)
                if let sid {
                    Task {
                        if let freshMessages = try? await client.fetchMessages(workspaceJid: wsJid, sessionId: sid) {
                            messagesBySessionKey[chatJid] = freshMessages
                        }
                        if let ctx = try? await client.fetchContextUsage(workspaceJid: wsJid, sessionId: sid) {
                            contextUsageBySessionKey[chatJid] = ctx
                        }
                    }
                }
            }
        case let .agentError(chatJid, message):
            reducerBySessionKey[chatJid]?.finish()
            if chatJid == activeSessionKey {
                chatError = message
            }
        }
    }

    private func reconcileIncomingMessage(_ message: ChatMessage, in key: String) {
        var list = messagesBySessionKey[key] ?? []
        if let existingIndex = list.firstIndex(where: { $0.id == message.id }) {
            list[existingIndex] = mergeMessage(incoming: message, existing: list[existingIndex])
            messagesBySessionKey[key] = list
            return
        }

        if message.isFromMe {
            if let syntheticId = syntheticReplyIdBySessionKey[key],
               let syntheticIndex = list.lastIndex(where: { $0.id == syntheticId }),
               messagesRepresentSameAssistantReply(list[syntheticIndex], message) {
                list[syntheticIndex] = mergeMessage(incoming: message, existing: list[syntheticIndex])
                messagesBySessionKey[key] = list
                syntheticReplyIdBySessionKey[key] = nil
                return
            }

            list.append(message)
            messagesBySessionKey[key] = list
            unmatchedAssistantMessageIdBySessionKey[key] = message.id
            return
        }

        syntheticReplyIdBySessionKey[key] = nil
        unmatchedAssistantMessageIdBySessionKey[key] = nil
        list.append(message)
        messagesBySessionKey[key] = list
    }

    private func reconcileAgentReply(
        chatJid key: String,
        text: String,
        runId: String?,
        steps: [StreamingStep]?
    ) {
        var list = messagesBySessionKey[key] ?? []
        let syntheticId = runId.flatMap { $0.isEmpty ? nil : "reply-\($0)" } ?? "reply-\(UUID().uuidString)"
        let synthetic = ChatMessage(
            id: syntheticId,
            chatJid: key,
            sender: "assistant",
            senderName: "HappyClaw",
            content: text,
            timestamp: ISO8601DateFormatter().string(from: Date()),
            isFromMe: true,
            turnId: runId,
            steps: steps
        )

        if let unmatchedId = unmatchedAssistantMessageIdBySessionKey[key],
           let existingIndex = list.lastIndex(where: { $0.id == unmatchedId }),
           messagesRepresentSameAssistantReply(list[existingIndex], synthetic) {
            list[existingIndex] = mergeMessage(incoming: list[existingIndex], existing: synthetic)
            messagesBySessionKey[key] = list
            unmatchedAssistantMessageIdBySessionKey[key] = nil
            return
        }

        if let existingIndex = list.firstIndex(where: { $0.id == synthetic.id }) {
            list[existingIndex] = mergeMessage(incoming: synthetic, existing: list[existingIndex])
            messagesBySessionKey[key] = list
            syntheticReplyIdBySessionKey[key] = synthetic.id
            return
        }

        list.append(synthetic)
        messagesBySessionKey[key] = list
        syntheticReplyIdBySessionKey[key] = synthetic.id
    }

    private func messagesRepresentSameAssistantReply(_ lhs: ChatMessage, _ rhs: ChatMessage) -> Bool {
        if let lhsTurn = lhs.turnId, !lhsTurn.isEmpty, lhsTurn == rhs.turnId {
            return true
        }
        let lhsText = lhs.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let rhsText = rhs.content.trimmingCharacters(in: .whitespacesAndNewlines)
        return !lhsText.isEmpty && lhsText == rhsText
    }

    private func mergeMessage(incoming: ChatMessage, existing: ChatMessage) -> ChatMessage {
        let resolvedSteps: [StreamingStep]?
        if let incomingSteps = incoming.steps, !incomingSteps.isEmpty {
            resolvedSteps = incomingSteps
        } else {
            resolvedSteps = existing.steps
        }
        return ChatMessage(
            id: incoming.id,
            chatJid: incoming.chatJid,
            sender: incoming.sender,
            senderName: incoming.senderName,
            content: incoming.content.isEmpty ? existing.content : incoming.content,
            timestamp: incoming.timestamp,
            isFromMe: incoming.isFromMe,
            turnId: incoming.turnId ?? existing.turnId,
            hasTrace: incoming.hasTrace ?? existing.hasTrace,
            deliveryStatus: incoming.deliveryStatus ?? existing.deliveryStatus,
            deliveryMode: incoming.deliveryMode ?? existing.deliveryMode,
            sourceKind: incoming.sourceKind ?? existing.sourceKind,
            steps: resolvedSteps
        )
    }

    private func appendMessageIfNeeded(_ message: ChatMessage, to key: String) {
        if !message.isFromMe {
            syntheticReplyIdBySessionKey[key] = nil
            unmatchedAssistantMessageIdBySessionKey[key] = nil
        }
        var list = messagesBySessionKey[key] ?? []
        if !list.contains(where: { $0.id == message.id }) {
            list.append(message)
            messagesBySessionKey[key] = list
        }
    }

    private func normalizeServerURL(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return trimmed
        }
        return "https://\(trimmed)"
    }

    // MARK: - Interactive Full-Platform Demo Mode

    public func enterDemoMode() {
        apiClient = nil
        authError = nil
        chatError = nil
        mfaChallenge = nil
        syntheticReplyIdBySessionKey = [:]
        unmatchedAssistantMessageIdBySessionKey = [:]
        currentUser = HappyClawFixtures.demoUser
        serverURLString = "https://happyclaw.example.com"
        wsConnected = true
        connectionState = .connected(demo: true)

        workspaces = HappyClawFixtures.workspaces
        expandedWorkspaces = Set(workspaces.map(\.jid))
        for ws in workspaces {
            sessionsByWorkspace[ws.jid] = HappyClawFixtures.sessions
            filesByWorkspace[ws.jid] = HappyClawFixtures.files
            modelOptionsByWorkspace[ws.jid] = HappyClawFixtures.modelOptions
        }

        selectedWorkspaceJid = workspaces.first?.jid
        selectedSessionId = HappyClawFixtures.sessions.first?.id

        if let key = activeSessionKey {
            messagesBySessionKey[key] = HappyClawFixtures.initialMessages
            contextUsageBySessionKey[key] = ContextUsage(usedTokens: 48_200, contextWindow: 200_000, percentage: 24.1)
            modelSummaryBySessionKey[key] = SessionModelSummary(connectionName: "HappyClaw Cloud", model: "claude-opus-4-6", effort: "high")
        }

        agentProfiles = HappyClawFixtures.agentProfiles
        automations = HappyClawFixtures.automations
        workItems = HappyClawFixtures.workItems
        memoryItems = HappyClawFixtures.memories
        skills = HappyClawFixtures.skills
        mcpServers = HappyClawFixtures.mcpServers
        plugins = HappyClawFixtures.plugins
        channelAccounts = HappyClawFixtures.channels
        usageSummary = HappyClawFixtures.usageSummary
        billingBalance = HappyClawFixtures.billingBalance
        monitorStatus = HappyClawFixtures.monitorStatus
    }

    private func simulateDemoReply(sessionKey: String, prompt: String) async {
        let userMsg = ChatMessage(
            id: "demo-u-\(UUID().uuidString)",
            chatJid: sessionKey,
            sender: currentUser?.id ?? "demo",
            senderName: "我",
            content: prompt,
            timestamp: ISO8601DateFormatter().string(from: Date()),
            isFromMe: false
        )
        appendMessageIfNeeded(userMsg, to: sessionKey)

        var reducer = StreamTurnReducer()
        reducer.start()
        reducer.apply(StreamEventPayload(eventType: "thinking_delta", text: "正在理解你的意图并检索工作区上下文与持久记忆…"))
        reducerBySessionKey[sessionKey] = reducer

        try? await Task.sleep(for: .milliseconds(380))
        reducer.apply(StreamEventPayload(eventType: "tool_use_start", toolUseId: "demo-tool-1", toolName: "workspace_memory_search"))
        reducerBySessionKey[sessionKey] = reducer

        try? await Task.sleep(for: .milliseconds(420))
        reducer.apply(StreamEventPayload(eventType: "tool_use_end", toolUseId: "demo-tool-1"))

        let replyChunks = [
            "已收到你的请求：**「\(prompt)」**。\n\n",
            "在当前 Demo 模式下，你可以继续体验：\n",
            "- 切换底部液态玻璃导航栏查看 **工作区 / 智能体 / 自动化 / 平台全景**\n",
            "- 进入「平台 → 外观与液态玻璃」实时切换 **Claude 暖陶土 / HappyClaw 翡翠青 / 极简石墨** 色板与衬线字体\n",
            "- 点击右上角信息按钮打开 **半屏玻璃检查器** 查看上下文用量与模型切换。",
        ]
        for chunk in replyChunks {
            reducer.apply(StreamEventPayload(eventType: "text_delta", text: chunk))
            reducerBySessionKey[sessionKey] = reducer
            try? await Task.sleep(for: .milliseconds(220))
        }

        reducer.finish()
        let assistantMsg = ChatMessage(
            id: "demo-a-\(UUID().uuidString)",
            chatJid: sessionKey,
            sender: "happyclaw",
            senderName: "HappyClaw",
            content: reducer.partialText,
            timestamp: ISO8601DateFormatter().string(from: Date()),
            isFromMe: true,
            steps: reducer.steps
        )
        appendMessageIfNeeded(assistantMsg, to: sessionKey)
        reducer.reset()
        reducerBySessionKey[sessionKey] = reducer
    }
}
