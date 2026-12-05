import HappyClawKit
import SwiftUI

/// Floating Liquid Glass composer bar using `GlassEffectContainer` + `.glassEffectID`
/// so the send button morphs fluidly between Send, Stop, and Queue/Steer states.
struct GlassComposerView: View {
    @Environment(AppStore.self) private var store
    @Namespace private var glassNamespace
    @FocusState private var isFocused: Bool

    private var isRunning: Bool {
        store.activeReducer.isStreaming
    }

    private var hasDraft: Bool {
        !store.composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        @Bindable var bindableStore = store

        GlassEffectContainer(spacing: 10) {
            VStack(spacing: 8) {
                // Compact floating metadata pill above the composer when active
                HStack(spacing: 8) {
                    Menu {
                        Button("排队（Queue · 当前轮结束后合批）") {
                            store.composerFollowUpMode = .queue
                        }
                        Button("插话（Steer · 中断当前轮立即执行）") {
                            store.composerFollowUpMode = .steer
                        }
                    } label: {
                        Label(
                            "\(store.activeModelSummary.model) · \(store.composerFollowUpMode == .steer ? "Steer" : "Queue")",
                            systemImage: "cpu"
                        )
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                    }
                    .liquidGlass(in: Capsule(), interactive: true)
                    .glassEffectID("model-pill", in: glassNamespace)

                    Spacer()

                    if !store.wsConnected && !store.isDemoMode {
                        Label("重连中", systemImage: "wifi.exclamationmark")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .liquidGlass(in: Capsule(), tint: .orange.opacity(0.25), interactive: false)
                    }
                }

                HStack(alignment: .bottom, spacing: 8) {
                    TextField("给 HappyClaw 发消息…", text: $bindableStore.composerText, axis: .vertical)
                        .lineLimit(1 ... 6)
                        .focused($isFocused)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .liquidGlass(
                            in: RoundedRectangle(cornerRadius: 22, style: .continuous),
                            interactive: true
                        )
                        .glassEffectID("composer-input", in: glassNamespace)

                    if isRunning && !hasDraft {
                        Button {
                            Task { await store.stopActiveSession() }
                        } label: {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 15, weight: .bold))
                                .frame(width: 40, height: 40)
                        }
                        .foregroundStyle(.white)
                        .liquidGlass(in: Circle(), tint: .red, interactive: true)
                        .glassEffectID("primary-action", in: glassNamespace)
                        .accessibilityLabel("停止当前任务")
                    } else {
                        Button {
                            Task { await store.sendCurrentDraft() }
                        } label: {
                            Image(systemName: isRunning && store.composerFollowUpMode == .steer ? "bolt.fill" : "arrow.up")
                                .font(.system(size: 16, weight: .bold))
                                .frame(width: 40, height: 40)
                        }
                        .foregroundStyle(hasDraft ? .white : .secondary)
                        .liquidGlass(
                            in: Circle(),
                            tint: hasDraft ? store.accentTheme.color : nil,
                            interactive: hasDraft
                        )
                        .glassEffectID("primary-action", in: glassNamespace)
                        .disabled(!hasDraft || store.isSending)
                        .accessibilityLabel("发送消息")
                    }
                }
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: isRunning)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: hasDraft)
    }
}
