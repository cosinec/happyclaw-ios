import Testing
@testable import HappyClawKit

@Suite("StreamTurnReducer")
struct StreamStepsTests {
    @Test("Reduces thinking, tool calls, and text deltas in chronological order")
    func reducesFullTurn() {
        var reducer = StreamTurnReducer()
        reducer.start()

        reducer.apply(StreamEventPayload(eventType: "thinking_start"), nowMs: 1000)
        reducer.apply(StreamEventPayload(eventType: "thinking_delta", text: "**检查鉴权中间件**\n先读取 auth.ts"), nowMs: 1100)
        reducer.apply(StreamEventPayload(eventType: "thinking_end", thinkingDurationMs: 420), nowMs: 1420)

        reducer.apply(
            StreamEventPayload(
                eventType: "tool_use_start",
                toolUseId: "call_1",
                toolName: "Read",
                toolInputSummary: "src/middleware/auth.ts"
            ),
            nowMs: 1500
        )
        reducer.apply(
            StreamEventPayload(
                eventType: "tool_result",
                toolUseId: "call_1",
                toolResultPreview: "170 lines read",
                isError: false
            ),
            nowMs: 1700
        )

        reducer.apply(StreamEventPayload(eventType: "text_delta", text: "已完成 "), nowMs: 1800)
        reducer.apply(StreamEventPayload(eventType: "text_delta", text: "Bearer 认证改造。"), nowMs: 1900)
        reducer.finish(at: 2000)

        #expect(reducer.partialText == "已完成 Bearer 认证改造。")
        #expect(reducer.isStreaming == false)
        #expect(reducer.steps.count == 2)
        #expect(reducer.steps[0].kind == .thinking)
        #expect(reducer.steps[0].title == "检查鉴权中间件")
        #expect(reducer.steps[0].durationMs == 420)
        #expect(reducer.steps[1].kind == .tool)
        #expect(reducer.steps[1].toolName == "Read")
        #expect(reducer.steps[1].status == .done)
        #expect(reducer.steps[1].resultPreview == "170 lines read")
    }

    @Test("Parses AskUserQuestion frames from WebSocket JSON")
    func parsesAskUserQuestionFrame() {
        let json = """
        {
          "type": "stream_event",
          "chatJid": "web:main#agent:s1",
          "event": {
            "eventType": "tool_use_start",
            "toolUseId": "q_1",
            "toolName": "AskUserQuestion",
            "toolInput": {
              "questions": [
                {
                  "question": "选择部署策略？",
                  "options": [
                    { "label": "独立仓库", "description": "推荐，与主仓解耦" },
                    { "label": "放进 fork", "description": "同仓维护" }
                  ]
                }
              ]
            }
          }
        }
        """

        let parsed = HappyClawWebSocketClient.parseFrame(json)
        guard case let .streamEvent(chatJid, payload) = parsed else {
            Issue.record("Expected streamEvent")
            return
        }
        #expect(chatJid == "web:main#agent:s1")
        #expect(payload.questions?.count == 1)
        #expect(payload.questions?.first?.question == "选择部署策略？")
        #expect(payload.questions?.first?.options == ["独立仓库", "放进 fork"])
    }
}
