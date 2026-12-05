import SwiftUI

public enum HappyClawAccentTheme: String, CaseIterable, Identifiable, Sendable {
    case teal
    case orange
    case neutral

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .teal: return "青碧 Teal"
        case .orange: return "暖橙 Orange"
        case .neutral: return "极简 Neutral"
        }
    }

    public var color: Color {
        switch self {
        case .teal:
            return Color(red: 0.051, green: 0.580, blue: 0.533)
        case .orange:
            return Color(red: 0.918, green: 0.345, blue: 0.047)
        case .neutral:
            return Color.primary
        }
    }
}

public enum HappyClawColorSchemePreference: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    public var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Adaptive Liquid Glass surface modifier for floating chrome controls.
/// Respects Reduce Transparency automatically by falling back to a crisp material surface.
struct LiquidGlassSurface<S: InsettableShape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: S
    let tint: Color?
    let interactive: Bool

    private var resolvedGlass: Glass {
        var glass = Glass.regular
        if let tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(
                    shape.fill(tint?.opacity(0.18) ?? Color(.secondarySystemBackground))
                )
                .overlay(
                    shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
                )
        } else {
            content.glassEffect(resolvedGlass, in: shape)
        }
    }
}

extension View {
    func liquidGlass<S: InsettableShape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = true
    ) -> some View {
        modifier(LiquidGlassSurface(shape: shape, tint: tint, interactive: interactive))
    }
}
