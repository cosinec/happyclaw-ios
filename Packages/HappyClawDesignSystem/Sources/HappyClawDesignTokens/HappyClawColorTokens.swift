import Foundation
import HappyClawCore

/// Platform-independent RGB color token (0.0...1.0) so tokens remain 100% unit-testable.
public struct RGBColorToken: Sendable, Equatable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double
    public let hex: String

    public init(hex: String, alpha: Double = 1.0) {
        self.hex = hex
        self.alpha = alpha
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.red = Double((value >> 16) & 0xFF) / 255.0
        self.green = Double((value >> 8) & 0xFF) / 255.0
        self.blue = Double(value & 0xFF) / 255.0
    }

    /// WCAG 2.1 relative luminance for automated contrast verification in tests.
    public var relativeLuminance: Double {
        func linearize(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(red) + 0.7152 * linearize(green) + 0.0722 * linearize(blue)
    }

    public func contrastRatio(with other: RGBColorToken) -> Double {
        let l1 = max(relativeLuminance, other.relativeLuminance)
        let l2 = min(relativeLuminance, other.relativeLuminance)
        return (l1 + 0.05) / (l2 + 0.05)
    }
}

/// Complete semantic color palette synchronized 1:1 with HappyClaw Web `globals.css`.
public struct HappyClawColorTokens: Sendable, Equatable {
    public let canvas: RGBColorToken
    public let surface: RGBColorToken
    public let elevated: RGBColorToken
    public let userBubble: RGBColorToken
    public let accent: RGBColorToken
    public let accentSoft: RGBColorToken
    public let textPrimary: RGBColorToken
    public let textSecondary: RGBColorToken
    public let textMuted: RGBColorToken
    public let border: RGBColorToken
    public let success: RGBColorToken
    public let warning: RGBColorToken
    public let danger: RGBColorToken
    public let isDark: Bool

    public static func resolve(scheme: HappyClawColorScheme, isDark: Bool) -> HappyClawColorTokens {
        switch (scheme, isDark) {
        // MARK: Default — Claude Warm Terracotta (HappyClaw Official Default)
        case (.orange, false):
            return HappyClawColorTokens(
                canvas: RGBColorToken(hex: "#FAF9F5"),
                surface: RGBColorToken(hex: "#F0EEE6"),
                elevated: RGBColorToken(hex: "#FDFCFA"),
                userBubble: RGBColorToken(hex: "#EFECE3"),
                accent: RGBColorToken(hex: "#C96442"),
                accentSoft: RGBColorToken(hex: "#C96442", alpha: 0.13),
                textPrimary: RGBColorToken(hex: "#141413"),
                textSecondary: RGBColorToken(hex: "#4B4843"),
                textMuted: RGBColorToken(hex: "#78736C"),
                border: RGBColorToken(hex: "#E1DFD8"),
                success: RGBColorToken(hex: "#2E7D5B"),
                warning: RGBColorToken(hex: "#B45309"),
                danger: RGBColorToken(hex: "#C53B3B"),
                isDark: false
            )
        case (.orange, true):
            return HappyClawColorTokens(
                canvas: RGBColorToken(hex: "#1A1917"),
                surface: RGBColorToken(hex: "#252320"),
                elevated: RGBColorToken(hex: "#2E2B27"),
                userBubble: RGBColorToken(hex: "#322E2A"),
                accent: RGBColorToken(hex: "#DF7B54"),
                accentSoft: RGBColorToken(hex: "#DF7B54", alpha: 0.18),
                textPrimary: RGBColorToken(hex: "#F6F4EE"),
                textSecondary: RGBColorToken(hex: "#CFCAC0"),
                textMuted: RGBColorToken(hex: "#9B958C"),
                border: RGBColorToken(hex: "#3A3631"),
                success: RGBColorToken(hex: "#4ADE80"),
                warning: RGBColorToken(hex: "#FBBF24"),
                danger: RGBColorToken(hex: "#F87171"),
                isDark: true
            )

        // MARK: Classic — HappyClaw Teal
        case (.teal, false):
            return HappyClawColorTokens(
                canvas: RGBColorToken(hex: "#F8FAFC"),
                surface: RGBColorToken(hex: "#EFF4F8"),
                elevated: RGBColorToken(hex: "#FFFFFF"),
                userBubble: RGBColorToken(hex: "#E6F4F1"),
                accent: RGBColorToken(hex: "#0D9488"),
                accentSoft: RGBColorToken(hex: "#0D9488", alpha: 0.12),
                textPrimary: RGBColorToken(hex: "#0F172A"),
                textSecondary: RGBColorToken(hex: "#334155"),
                textMuted: RGBColorToken(hex: "#64748B"),
                border: RGBColorToken(hex: "#DCE4EC"),
                success: RGBColorToken(hex: "#0F9D58"),
                warning: RGBColorToken(hex: "#D97706"),
                danger: RGBColorToken(hex: "#DC2626"),
                isDark: false
            )
        case (.teal, true):
            return HappyClawColorTokens(
                canvas: RGBColorToken(hex: "#0F172A"),
                surface: RGBColorToken(hex: "#172236"),
                elevated: RGBColorToken(hex: "#1E293B"),
                userBubble: RGBColorToken(hex: "#16333B"),
                accent: RGBColorToken(hex: "#2DD4BF"),
                accentSoft: RGBColorToken(hex: "#2DD4BF", alpha: 0.16),
                textPrimary: RGBColorToken(hex: "#F8FAFC"),
                textSecondary: RGBColorToken(hex: "#CBD5E1"),
                textMuted: RGBColorToken(hex: "#94A3B8"),
                border: RGBColorToken(hex: "#2B3A52"),
                success: RGBColorToken(hex: "#34D399"),
                warning: RGBColorToken(hex: "#FBBF24"),
                danger: RGBColorToken(hex: "#F87171"),
                isDark: true
            )

        // MARK: Minimal — Monochrome Neutral
        case (.neutral, false):
            return HappyClawColorTokens(
                canvas: RGBColorToken(hex: "#FAFAFA"),
                surface: RGBColorToken(hex: "#F2F2F4"),
                elevated: RGBColorToken(hex: "#FFFFFF"),
                userBubble: RGBColorToken(hex: "#ECECEE"),
                accent: RGBColorToken(hex: "#18181B"),
                accentSoft: RGBColorToken(hex: "#18181B", alpha: 0.09),
                textPrimary: RGBColorToken(hex: "#111113"),
                textSecondary: RGBColorToken(hex: "#3F3F46"),
                textMuted: RGBColorToken(hex: "#71717A"),
                border: RGBColorToken(hex: "#E4E4E7"),
                success: RGBColorToken(hex: "#16A34A"),
                warning: RGBColorToken(hex: "#CA8A04"),
                danger: RGBColorToken(hex: "#DC2626"),
                isDark: false
            )
        case (.neutral, true):
            return HappyClawColorTokens(
                canvas: RGBColorToken(hex: "#0C0C0E"),
                surface: RGBColorToken(hex: "#16161A"),
                elevated: RGBColorToken(hex: "#1F1F24"),
                userBubble: RGBColorToken(hex: "#27272D"),
                accent: RGBColorToken(hex: "#F4F4F5"),
                accentSoft: RGBColorToken(hex: "#F4F4F5", alpha: 0.14),
                textPrimary: RGBColorToken(hex: "#FAFAFA"),
                textSecondary: RGBColorToken(hex: "#D4D4D8"),
                textMuted: RGBColorToken(hex: "#A1A1AA"),
                border: RGBColorToken(hex: "#2E2E35"),
                success: RGBColorToken(hex: "#4ADE80"),
                warning: RGBColorToken(hex: "#FACC15"),
                danger: RGBColorToken(hex: "#F87171"),
                isDark: true
            )
        }
    }
}

/// Shared layout & Liquid Glass spacing scale.
public enum HappyClawMetrics {
    public static let cornerSmall: Double = 12
    public static let cornerMedium: Double = 18
    public static let cornerLarge: Double = 24
    public static let cornerPill: Double = 999
    public static let pagePadding: Double = 16
    public static let cardPadding: Double = 14
    public static let sectionSpacing: Double = 18
}
