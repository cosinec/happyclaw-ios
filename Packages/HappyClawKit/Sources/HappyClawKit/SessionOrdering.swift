import Foundation

/// Mirrors HappyClaw's `shared/session-order.ts`:
/// pinned sessions first, then by most recent activity (`lastActiveAt ?? createdAt`),
/// with deterministic ID tie-breaking.
public enum SessionOrdering {
    public static func sort(_ sessions: [SessionInfo]) -> [SessionInfo] {
        sessions.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            let lhsTime = parseISO8601(lhs.lastActiveAt ?? lhs.createdAt)
            let rhsTime = parseISO8601(rhs.lastActiveAt ?? rhs.createdAt)
            if lhsTime != rhsTime {
                return lhsTime > rhsTime
            }
            return lhs.id < rhs.id
        }
    }

    private static func parseISO8601(_ value: String) -> TimeInterval {
        let withFractional = ISO8601DateFormatter()
        withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFractional.date(from: value) {
            return date.timeIntervalSince1970
        }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: value)?.timeIntervalSince1970 ?? 0
    }
}
