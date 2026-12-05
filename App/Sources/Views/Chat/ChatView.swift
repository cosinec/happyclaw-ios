import HappyClawKit
import SwiftUI

struct ChatView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    if let error = store.chatError {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.red.opacity(0.1))
                            )
                    }

                    ForEach(store.activeMessages) { message in
                        MessageBubbleView(message: message)
                            .id(message.id)
                    }

                    let reducer = store.activeReducer
                    if reducer.isStreaming || !reducer.partialText.isEmpty || !reducer.steps.isEmpty {
                        StreamingTurnView(reducer: reducer)
                            .id("active-stream")
                    }

                    Color.clear
                        .frame(height: 16)
                        .id("bottom-anchor")
                }
                .padding(.horizontal, horizontalSizeClass == .regular ? 24 : 14)
                .padding(.top, 12)
                .frame(maxWidth: 860)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                GlassComposerView()
                    .frame(maxWidth: 860)
                    .padding(.horizontal, horizontalSizeClass == .regular ? 24 : 12)
                    .padding(.bottom, 6)
            }
            .onChange(of: store.activeMessages.count) { _, _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("bottom-anchor", anchor: .bottom)
                }
            }
            .onChange(of: store.activeReducer.partialText) { _, _ in
                proxy.scrollTo("bottom-anchor", anchor: .bottom)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(store.selectedSession?.name ?? "会话")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if let usage = store.activeContextUsage, let pct = usage.percentage {
                    contextGaugeButton(percentage: pct)
                }

                Button {
                    withAnimation(.snappy) {
                        store.inspectorPresented.toggle()
                    }
                } label: {
                    Image(systemName: "sidebar.right")
                }
                .accessibilityLabel("工作区检查器")
            }
        }
    }

    private func contextGaugeButton(percentage: Double) -> some View {
        Button {
            withAnimation(.snappy) {
                store.inspectorPresented = true
            }
        } label: {
            Text("\(Int(percentage.rounded()))%")
                .font(.caption.monospacedDigit().weight(.semibold))
        }
        .accessibilityLabel("上下文占用 \(Int(percentage.rounded()))%")
    }
}
