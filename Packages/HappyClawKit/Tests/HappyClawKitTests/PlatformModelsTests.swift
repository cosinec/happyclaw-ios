import Foundation
import Testing
@testable import HappyClawKit

@Suite("PlatformModels")
struct PlatformModelsTests {
    @Test("AgentProfile decodes with safe defaults")
    func agentProfileDecodesWithDefaults() throws {
        let json = """
        {
          "id": "ag_01",
          "name": "研究助手",
          "avatar_emoji": "🧭",
          "is_built_in": false,
          "workspace_count": 3
        }
        """
        let profile = try JSONDecoder().decode(AgentProfile.self, from: Data(json.utf8))
        #expect(profile.id == "ag_01")
        #expect(profile.name == "研究助手")
        #expect(profile.avatarEmoji == "🧭")
        #expect(profile.workspaceCount == 3)
        #expect(profile.isBuiltIn == false)
        #expect(profile.tags.isEmpty)
    }

    @Test("AutomationSchedule formats human-readable summaries")
    func automationScheduleDisplaySummary() {
        let cron = AutomationSchedule(kind: "cron", cronExpr: "0 9 * * 1-5")
        #expect(cron.displaySummary == "0 9 * * 1-5")

        let interval = AutomationSchedule(kind: "interval", intervalMs: 900_000)
        #expect(interval.displaySummary == "每 15 分钟")

        let manual = AutomationSchedule(kind: "manual")
        #expect(manual.displaySummary == "手动触发")
    }

    @Test("WorkspaceMemory falls back cleanly on unknown future kinds")
    func workspaceMemoryUnknownKindFallsBackToFact() throws {
        let json = """
        {
          "id": "mem_99",
          "kind": "future_kind",
          "title": "前向兼容字段测试",
          "content": "服务端新增类型时客户端不会崩溃"
        }
        """
        let item = try JSONDecoder().decode(WorkspaceMemoryItem.self, from: Data(json.utf8))
        #expect(item.kind == .fact)
        #expect(item.revision == 1)
    }

    @Test("UsageModelStat aggregates total tokens")
    func usageModelStatComputesTotalTokens() {
        let stat = UsageModelStat(model: "claude-sonnet-4-6", inputTokens: 1200, outputTokens: 800, costUSD: 0.02)
        #expect(stat.totalTokens == 2000)
        #expect(stat.id == "claude-sonnet-4-6")
    }

    @Test("Real HappyClaw server schemas decode cleanly across domains")
    func realServerSchemasDecodeCleanly() throws {
        let agentJSON = """
        {
          "id": "ag_main",
          "name": "HappyClaw",
          "is_default": true,
          "model": "gemini-4-argon-medium",
          "updated_at": "2026-11-09T11:53:22.372Z"
        }
        """
        let agent = try JSONDecoder().decode(AgentProfile.self, from: Data(agentJSON.utf8))
        #expect(agent.isBuiltIn == true)
        #expect(agent.modelSummary == "gemini-4-argon-medium")

        let autoJSON = """
        {
          "id": "auto_1",
          "name": "网关模型巡检",
          "prompt": "",
          "scriptCommand": "npx tsx check.ts",
          "status": "active",
          "silentWhenIdle": true,
          "nextFireAt": "2026-12-05T10:15:00.000Z",
          "lastFiredAt": "2026-12-05T04:15:00.011Z",
          "lastRunStatus": "success"
        }
        """
        let automation = try JSONDecoder().decode(AutomationItem.self, from: Data(autoJSON.utf8))
        #expect(automation.nextRunAt == "2026-12-05T10:15:00.000Z")
        #expect(automation.lastRunAt == "2026-12-05T04:15:00.011Z")
        #expect(automation.prompt == "npx tsx check.ts")

        let runJSON = """
        {
          "id": "run_1",
          "status": "success",
          "firedAt": "2026-12-05T04:15:00.011Z",
          "finishedAt": "2026-12-05T04:15:05.459Z",
          "resultText": "所有检查通过",
          "silenced": true
        }
        """
        let run = try JSONDecoder().decode(AutomationRunRecord.self, from: Data(runJSON.utf8))
        #expect(run.startedAt == "2026-12-05T04:15:00.011Z")
        #expect(run.summary == "所有检查通过")
        #expect(run.silenced == true)

        let memJSON = """
        {
          "id": "wmi_1",
          "kind": "decision",
          "title": "采用 4 层 SwiftPM",
          "content": "分层解耦",
          "revision": 2,
          "updatedAt": "2026-12-01T17:25:22.104Z"
        }
        """
        let mem = try JSONDecoder().decode(WorkspaceMemoryItem.self, from: Data(memJSON.utf8))
        #expect(mem.updatedAt == "2026-12-01T17:25:22.104Z")
        #expect(mem.revision == 2)

        let sessJSON = """
        {
          "id": "sess_1",
          "name": "域名查询",
          "status": "idle",
          "created_at": "2026-12-02T05:19:33.634Z",
          "latest_message": {
            "content": "已查到域名注册信息",
            "timestamp": "2026-12-02T16:03:50.731Z"
          }
        }
        """
        let sess = try JSONDecoder().decode(SessionInfo.self, from: Data(sessJSON.utf8))
        #expect(sess.lastMessagePreview == "已查到域名注册信息")
        #expect(sess.lastActiveAt == "2026-12-02T16:03:50.731Z")
    }
}
