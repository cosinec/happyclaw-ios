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
}
