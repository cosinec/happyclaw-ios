import Testing
@testable import HappyClawKit

@Suite("SessionOrdering")
struct SessionOrderingTests {
    @Test("Pinned sessions come first, then newest activity")
    func sortsPinnedBeforeUnpinnedByActivity() {
        let sessions = [
            SessionInfo(id: "s1", name: "Old Unpinned", createdAt: "2026-12-01T08:00:00Z", lastActiveAt: "2026-12-02T10:00:00Z"),
            SessionInfo(id: "s2", name: "New Unpinned", createdAt: "2026-12-04T08:00:00Z", lastActiveAt: "2026-12-05T08:00:00Z"),
            SessionInfo(id: "s3", name: "Pinned Older", createdAt: "2026-12-01T08:00:00Z", lastActiveAt: "2026-12-01T09:00:00Z", pinnedAt: "2026-12-01T10:00:00Z"),
            SessionInfo(id: "s4", name: "Pinned Newer", createdAt: "2026-12-01T08:00:00Z", lastActiveAt: "2026-12-04T09:00:00Z", pinnedAt: "2026-12-02T10:00:00Z"),
        ]

        let sorted = SessionOrdering.sort(sessions)
        #expect(sorted.map(\.id) == ["s4", "s3", "s2", "s1"])
    }

    @Test("Runtime JID splits and joins cleanly")
    func sessionAddressRoundTrip() {
        let jid = SessionAddress.runtimeJid(workspaceJid: "web:abc", sessionId: "sess-1")
        #expect(jid == "web:abc#agent:sess-1")
        let parts = SessionAddress.split(jid)
        #expect(parts.workspaceJid == "web:abc")
        #expect(parts.sessionId == "sess-1")
    }
}
