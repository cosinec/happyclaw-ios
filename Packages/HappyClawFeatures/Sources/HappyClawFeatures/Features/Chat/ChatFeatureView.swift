import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens
import HappyClawKit

struct ChatFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @State private var showWorkspacePicker = false

    private var horizontalPadding: CGFloat {
        #if os(iOS)
        return horizontalSizeClass == .regular ? 24 : 14
        #else
        return 24
        #endif
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 16) {
                    if store.activeMessages.isEmpty && !store.activeReducer.isStreaming {
                        emptyConversationHero
                    } else {
                        if store.activeHasMoreMessages {
                            Button {
                                Task { await store.loadOlderMessages() }
                            } label: {
                                HStack(spacing: 6) {
                                    if store.isLoadingOlderMessages {
                                        ProgressView().controlSize(.small)
                                    } else {
                                        Image(systemName: "clock.arrow.circlepath")
                                            .font(.caption)
                                    }
                                    Text(store.isLoadingOlderMessages ? "正在加载更早消息…" : "加载更早消息")
                                        .font(.caption.weight(.medium))
                                }
                                .foregroundStyle(palette.textSecondary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .hcPaperCard(cornerRadius: 16)
                            }
                            .buttonStyle(.plain)
                            .disabled(store.isLoadingOlderMessages)
                        }
                        ForEach(store.activeMessages) { message in
                            ChatMessageRow(message: message)
                                .id(message.id)
                        }
                        if store.activeReducer.isStreaming {
                            StreamingTurnRow(reducer: store.activeReducer)
                                .id("streaming-turn")
                        }
                    }

                    if let error = store.chatError {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.circle.fill")
                            Text(error)
                                .font(.caption)
                        }
                        .foregroundStyle(palette.danger)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(palette.danger.opacity(0.10)))
                    }
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 12)
                .padding(.bottom, 16)
                .frame(maxWidth: 860)
                .frame(maxWidth: .infinity)
            }
            .background(palette.canvas.ignoresSafeArea())
            .hcSoftScrollEdge()
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: store.activeMessages.last?.id) { _, lastId in
                if let lastId {
                    withAnimation(.easeOut(duration: 0.25)) {
                        proxy.scrollTo(lastId, anchor: .bottom)
                    }
                }
            }
            .onChange(of: store.activeReducer.partialText) { _, _ in
                if store.activeReducer.isStreaming {
                    proxy.scrollTo("streaming-turn", anchor: .bottom)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HCGlassEffectGroup(spacing: 10) {
                    VStack(alignment: .trailing, spacing: 10) {
                        if !store.activeMessages.isEmpty || store.activeReducer.isStreaming {
                            Button {
                                withAnimation(.easeOut(duration: 0.25)) {
                                    if store.activeReducer.isStreaming {
                                        proxy.scrollTo("streaming-turn", anchor: .bottom)
                                    } else if let lastId = store.activeMessages.last?.id {
                                        proxy.scrollTo(lastId, anchor: .bottom)
                                    }
                                }
                            } label: {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(palette.textPrimary)
                                    .frame(width: 36, height: 36)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .hcLiquidGlass(in: Circle(), interactive: true)
                            .accessibilityLabel("滚动到最新消息")
                        }

                        GlassChatComposer()
                    }
                    .frame(maxWidth: 860)
                    .padding(.horizontal, horizontalPadding)
                    .padding(.top, 4)
                    .padding(.bottom, 6)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle(store.selectedSession?.name ?? "HappyClaw")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button {
                    showWorkspacePicker = true
                } label: {
                    HStack(spacing: 7) {
                        if let emoji = store.selectedWorkspace?.agentProfileAvatarEmoji, !emoji.isEmpty {
                            Text(emoji)
                                .font(.caption)
                        } else {
                            HCBrandMark(size: 20)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 4) {
                                Text(store.selectedWorkspace?.name ?? "HappyClaw")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(palette.textMuted)
                            }
                            Text(store.selectedSession?.name ?? "主对话")
                                .font(.caption2)
                                .foregroundStyle(palette.textMuted)
                                .lineLimit(1)
                        }
                        Circle()
                            .fill(store.wsConnected ? palette.success : palette.warning)
                            .frame(width: 6, height: 6)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("切换工作区与会话")
            }

            ToolbarItemGroup(placement: .primaryAction) {
                if let pct = store.activeContextUsage?.percentage {
                    Button {
                        store.inspectorPresented.toggle()
                    } label: {
                        Text("\(Int(pct.rounded()))%")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                    }
                    .accessibilityLabel("上下文用量 \(Int(pct.rounded()))%")
                }

                Button {
                    if let wsJid = store.selectedWorkspaceJid {
                        Task { await store.createSession(in: wsJid) }
                    }
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("新建会话")

                Button {
                    store.inspectorPresented.toggle()
                } label: {
                    Image(systemName: "sidebar.right")
                }
                .accessibilityLabel("会话检查器")
            }
        }
        .sheet(isPresented: $showWorkspacePicker) {
            QuickWorkspaceSwitcherSheet()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var emptyConversationHero: some View {
        VStack(spacing: 16) {
            HCBrandMark(size: 56)
                .padding(.top, 24)
            Text("你好，我是 HappyClaw")
                .font(.title3.weight(.bold))
                .foregroundStyle(palette.textPrimary)
            Text("在当前工作区发起对话、调用工具、读写记忆或编排定时任务。")
                .font(.subheadline)
                .foregroundStyle(palette.textMuted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)

            VStack(spacing: 8) {
                ForEach(quickPrompts, id: \.self) { prompt in
                    Button {
                        Task { await store.sendCurrentDraft(overrideText: prompt) }
                    } label: {
                        HStack {
                            Text(prompt)
                                .font(.subheadline)
                                .foregroundStyle(palette.textPrimary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(palette.accent)
                        }
                        .padding(13)
                        .hcPaperCard(cornerRadius: 14)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 6)
        }
    }

    private var quickPrompts: [String] {
        [
            "总结这个工作区的当前进展和待办事项",
            "检查所有定时自动化任务和 IM 渠道健康状态",
            "帮我检索工作区记忆里的关键架构决策",
        ]
    }
}

private struct QuickWorkspaceSwitcherSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.workspaces) { ws in
                    Section {
                        let sessions = store.sessionsByWorkspace[ws.jid] ?? []
                        ForEach(sessions) { sess in
                            Button {
                                Task {
                                    await store.selectSession(workspaceJid: ws.jid, sessionId: sess.id)
                                    dismiss()
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(sess.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(palette.textPrimary)
                                        if let preview = sess.lastMessagePreview {
                                            Text(preview)
                                                .font(.caption)
                                                .foregroundStyle(palette.textMuted)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    if store.selectedWorkspaceJid == ws.jid && store.selectedSessionId == sess.id {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(palette.accent)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        HStack(spacing: 6) {
                            if let emoji = ws.agentProfileAvatarEmoji, !emoji.isEmpty {
                                Text(emoji)
                            } else {
                                HCBrandMark(size: 16)
                            }
                            Text(ws.name)
                            Spacer()
                            Text(ws.executionMode ?? "host")
                                .font(.caption2)
                                .foregroundStyle(palette.textMuted)
                        }
                    }
                }
            }
            .navigationTitle("切换工作区与会话")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
