import SwiftUI
import HappyClawDesignTokens

/// Apple iOS 26 Liquid Glass surface modifier for floating chrome controls
/// (navigation pills, toolbar buttons, floating composer, floating tab bar).
///
/// Follows Apple HIG layering:
/// - Uses native `.glassEffect(.regular.interactive(), in: shape)` on iOS 26 / Xcode 26+ SDK.
/// - Respects `accessibilityReduceTransparency` with a crisp elevated paper surface fallback.
/// - Never apply to dense reading prose or stacked content lists (use `HCPaperCard` instead).
public struct HCLiquidGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.hcPalette) private var palette
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let shape: S
    let interactive: Bool
    let tinted: Bool

    public init(shape: S, interactive: Bool = true, tinted: Bool = false) {
        self.shape = shape
        self.interactive = interactive
        self.tinted = tinted
    }

    public func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(
                    shape.fill(tinted ? palette.accentSoft : palette.elevated)
                        .overlay(shape.strokeBorder(palette.border, lineWidth: 0.75))
                        .shadow(color: Color.black.opacity(palette.isDark ? 0.35 : 0.08), radius: 12, y: 4)
                )
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, macOS 26.0, *) {
                content.glassEffect(resolvedNativeGlass, in: shape)
            } else {
                fallbackGlass(content)
            }
            #else
            fallbackGlass(content)
            #endif
        }
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, macOS 26.0, *)
    private var resolvedNativeGlass: Glass {
        var glass = Glass.regular
        if tinted {
            glass = glass.tint(palette.accent.opacity(0.22))
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
    #endif

    @ViewBuilder
    private func fallbackGlass(_ content: Content) -> some View {
        content
            .background(
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(
                        shape.fill(
                            tinted
                                ? palette.accent.opacity(palette.isDark ? 0.22 : 0.12)
                                : palette.elevated.opacity(palette.isDark ? 0.38 : 0.56)
                        )
                    )
                    .overlay(
                        shape.strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(palette.isDark ? 0.22 : 0.72),
                                    palette.border.opacity(0.65),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                    )
                    .shadow(
                        color: Color.black.opacity(palette.isDark ? 0.36 : 0.09),
                        radius: 16,
                        y: 6
                    )
            )
    }
}

public extension View {
    /// Apply Apple iOS 26 Liquid Glass styling to floating navigation/control surfaces.
    func hcLiquidGlass<S: InsettableShape>(
        in shape: S = Capsule(),
        interactive: Bool = true,
        tinted: Bool = false
    ) -> some View {
        modifier(HCLiquidGlassModifier(shape: shape, interactive: interactive, tinted: tinted))
    }

    /// Clean warm paper surface for content cards, lists, and settings groups (non-glass layer).
    func hcPaperCard(cornerRadius: CGFloat = HappyClawMetrics.cornerMedium) -> some View {
        modifier(HCPaperCardModifier(cornerRadius: cornerRadius))
    }
}

private struct HCPaperCardModifier: ViewModifier {
    @Environment(\.hcPalette) private var palette
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.elevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(palette.border.opacity(palette.isDark ? 0.7 : 0.85), lineWidth: 0.75)
                    )
                    .shadow(
                        color: Color.black.opacity(palette.isDark ? 0.20 : 0.035),
                        radius: 8,
                        y: 2
                    )
            )
    }
}
