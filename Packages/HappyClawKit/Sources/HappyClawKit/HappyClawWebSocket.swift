import Foundation

public enum HappyClawSocketEvent: Sendable {
    case connected
    case disconnected(reason: String?)
    case newMessage(chatJid: String, message: ChatMessage)
    case agentReply(chatJid: String, text: String, runId: String?)
    case streamEvent(chatJid: String, payload: StreamEventPayload)
    case runStarted(chatJid: String, runId: String?)
    case runFinished(chatJid: String, runId: String?)
    case agentError(chatJid: String, message: String)
}

public actor HappyClawWebSocketClient {
    private let baseURL: URL
    private let sessionToken: String
    private let session: URLSession
    private var socketTask: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var isStopped = false

    public init(baseURL: URL, sessionToken: String, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.sessionToken = sessionToken
        self.session = session
    }

    public func events() -> AsyncStream<HappyClawSocketEvent> {
        AsyncStream { continuation in
            let runner = Task {
                await self.connectLoop(continuation: continuation)
            }
            continuation.onTermination = { _ in
                runner.cancel()
                Task { await self.disconnect() }
            }
        }
    }

    public func disconnect() {
        isStopped = true
        receiveTask?.cancel()
        receiveTask = nil
        socketTask?.cancel(with: .goingAway, reason: nil)
        socketTask = nil
    }

    private func connectLoop(continuation: AsyncStream<HappyClawSocketEvent>.Continuation) async {
        isStopped = false
        var backoffSeconds: UInt64 = 1

        while !Task.isCancelled && !isStopped {
            guard let wsURL = makeWebSocketURL() else {
                continuation.yield(.disconnected(reason: "无效的 WebSocket 地址"))
                break
            }

            var request = URLRequest(url: wsURL)
            request.setValue("Bearer \(sessionToken)", forHTTPHeaderField: "Authorization")
            request.setValue("HappyClaw-iOS/0.1", forHTTPHeaderField: "User-Agent")

            let task = session.webSocketTask(with: request)
            socketTask = task
            task.resume()
            continuation.yield(.connected)
            backoffSeconds = 1

            do {
                while !Task.isCancelled && !isStopped {
                    let message = try await task.receive()
                    switch message {
                    case let .string(text):
                        if let parsed = Self.parseFrame(text) {
                            continuation.yield(parsed)
                        }
                    case let .data(data):
                        if let text = String(data: data, encoding: .utf8),
                           let parsed = Self.parseFrame(text) {
                            continuation.yield(parsed)
                        }
                    @unknown default:
                        break
                    }
                }
            } catch {
                if !isStopped && !Task.isCancelled {
                    continuation.yield(.disconnected(reason: error.localizedDescription))
                }
            }

            task.cancel(with: .goingAway, reason: nil)
            socketTask = nil

            guard !isStopped && !Task.isCancelled else { break }
            try? await Task.sleep(nanoseconds: backoffSeconds * 1_000_000_000)
            backoffSeconds = min(backoffSeconds * 2, 16)
        }

        continuation.finish()
    }

    private func makeWebSocketURL() -> URL? {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        switch components.scheme?.lowercased() {
        case "https": components.scheme = "wss"
        case "http": components.scheme = "ws"
        case "wss", "ws": break
        default: return nil
        }
        let basePath = components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path
        components.path = basePath + "/ws"
        return components.url
    }

    public static func parseFrame(_ raw: String) -> HappyClawSocketEvent? {
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else {
            return nil
        }

        let chatJid = (json["chatJid"] as? String)
            ?? (json["chat_jid"] as? String)
            ?? ""

        switch type {
        case "new_message":
            guard let msgObj = json["message"],
                  let msgData = try? JSONSerialization.data(withJSONObject: msgObj),
                  let msg = try? JSONDecoder().decode(ChatMessage.self, from: msgData) else {
                return nil
            }
            return .newMessage(chatJid: chatJid.isEmpty ? msg.chatJid : chatJid, message: msg)

        case "agent_reply":
            let text = (json["text"] as? String) ?? ""
            let runId = json["runId"] as? String
            return .agentReply(chatJid: chatJid, text: text, runId: runId)

        case "stream_event":
            guard let event = json["event"] as? [String: Any],
                  let eventType = event["eventType"] as? String else {
                return nil
            }
            let questions = parseQuestions(from: event["toolInput"])
            let payload = StreamEventPayload(
                eventType: eventType,
                text: event["text"] as? String,
                thinkingDurationMs: event["thinkingDurationMs"] as? Int,
                toolUseId: event["toolUseId"] as? String,
                toolName: event["toolName"] as? String,
                skillName: event["skillName"] as? String,
                toolInputSummary: event["toolInputSummary"] as? String,
                toolResultPreview: event["toolResultPreview"] as? String,
                isError: event["isError"] as? Bool,
                taskId: event["taskId"] as? String,
                taskDescription: event["taskDescription"] as? String,
                taskStatus: event["taskStatus"] as? String,
                summary: event["summary"] as? String,
                statusText: event["statusText"] as? String,
                progress: event["progress"] as? Bool,
                questions: questions
            )
            return .streamEvent(chatJid: chatJid, payload: payload)

        case "run_started":
            return .runStarted(chatJid: chatJid, runId: json["runId"] as? String)

        case "run_finished":
            return .runFinished(chatJid: chatJid, runId: json["runId"] as? String)

        case "agent_error":
            let message = (json["error"] as? String) ?? (json["message"] as? String) ?? "运行失败"
            return .agentError(chatJid: chatJid, message: message)

        default:
            return nil
        }
    }

    private static func parseQuestions(from raw: Any?) -> [StepQuestion]? {
        guard let dict = raw as? [String: Any] else { return nil }
        let items: [[String: Any]]
        if let list = dict["questions"] as? [[String: Any]] {
            items = list
        } else if dict["question"] is String {
            items = [dict]
        } else {
            return nil
        }

        let parsed: [StepQuestion] = items.prefix(4).compactMap { entry in
            guard let question = (entry["question"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !question.isEmpty else {
                return nil
            }
            let multi = (entry["multiSelect"] as? Bool) ?? false
            var options: [String] = []
            var descriptions: [String] = []
            if let rawOptions = entry["options"] as? [Any] {
                for item in rawOptions.prefix(10) {
                    if let optDict = item as? [String: Any],
                       let label = (optDict["label"] as? String) ?? (optDict["value"] as? String) {
                        options.append(label)
                        descriptions.append((optDict["description"] as? String) ?? "")
                    } else if let str = item as? String {
                        options.append(str)
                        descriptions.append("")
                    }
                }
            }
            guard !options.isEmpty else { return nil }
            return StepQuestion(
                question: question,
                multiSelect: multi,
                options: options,
                descriptions: descriptions
            )
        }
        return parsed.isEmpty ? nil : parsed
    }
}
