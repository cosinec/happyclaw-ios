import Testing
@testable import HappyClawKit

@Suite("HappyClawWebSocketClient")
struct HappyClawWebSocketTests {
    @Test("Parses new_message, agent_reply, run lifecycle, and agent_error frames")
    func parsesStandardFrames() {
        let newMessageJSON = """
        {
          "type": "new_message",
          "chatJid": "web:w1#agent:s1",
          "message": {
            "id": "m1",
            "chat_jid": "web:w1#agent:s1",
            "sender": "u1",
            "sender_name": "Alice",
            "content": "hello",
            "timestamp": "2026-12-05T08:00:00Z",
            "is_from_me": false
          }
        }
        """
        if case let .newMessage(chatJid, msg) = HappyClawWebSocketClient.parseFrame(newMessageJSON) {
            #expect(chatJid == "web:w1#agent:s1")
            #expect(msg.id == "m1")
            #expect(msg.content == "hello")
        } else {
            Issue.record("Expected newMessage")
        }

        let replyJSON = #"{"type":"agent_reply","chatJid":"web:w1#agent:s1","text":"done","runId":"r1"}"#
        if case let .agentReply(chatJid, text, runId) = HappyClawWebSocketClient.parseFrame(replyJSON) {
            #expect(chatJid == "web:w1#agent:s1")
            #expect(text == "done")
            #expect(runId == "r1")
        } else {
            Issue.record("Expected agentReply")
        }

        let startedJSON = #"{"type":"run_started","chatJid":"web:w1#agent:s1","runId":"r1"}"#
        if case let .runStarted(chatJid, runId) = HappyClawWebSocketClient.parseFrame(startedJSON) {
            #expect(chatJid == "web:w1#agent:s1")
            #expect(runId == "r1")
        } else {
            Issue.record("Expected runStarted")
        }

        let finishedJSON = #"{"type":"run_finished","chatJid":"web:w1#agent:s1","runId":"r1"}"#
        if case let .runFinished(chatJid, runId) = HappyClawWebSocketClient.parseFrame(finishedJSON) {
            #expect(chatJid == "web:w1#agent:s1")
            #expect(runId == "r1")
        } else {
            Issue.record("Expected runFinished")
        }

        let errorJSON = #"{"type":"agent_error","chatJid":"web:w1#agent:s1","error":"rate limited"}"#
        if case let .agentError(chatJid, message) = HappyClawWebSocketClient.parseFrame(errorJSON) {
            #expect(chatJid == "web:w1#agent:s1")
            #expect(message == "rate limited")
        } else {
            Issue.record("Expected agentError")
        }
    }

    @Test("Ignores unknown or malformed frames safely")
    func ignoresUnknownAndInvalidFrames() {
        #expect(HappyClawWebSocketClient.parseFrame("not-json") == nil)
        #expect(HappyClawWebSocketClient.parseFrame(#"{"type":"pong"}"#) == nil)
        #expect(HappyClawWebSocketClient.parseFrame(#"{"type":"stream_event"}"#) == nil)
    }
}
