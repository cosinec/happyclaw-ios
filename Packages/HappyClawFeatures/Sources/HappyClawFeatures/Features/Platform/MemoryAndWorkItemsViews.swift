import SwiftUI
import HappyClawCore
import HappyClawDesignSystem
import HappyClawDesignTokens
import HappyClawKit

struct MemoryFeatureView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette
    @State private var selectedKind: MemoryKind? = nil
    @State private var searchQuery = ""
    @State private var showAddSheet = false
    @State private var newKind: MemoryKind = .fact
    @State private var newTitle = ""
    @State private var newContent = ""

    private var filtered: [WorkspaceMemoryItem] {
        store.memoryItems.filter { item in
            let kindMatch = selectedKind == nil || item.kind == selectedKind
            let queryMatch = searchQuery.isEmpty
                || item.title.localizedCaseInsensitiveContains(searchQuery)
                || item.content.localizedCaseInsensitiveContains(searchQuery)
            return kindMatch && queryMatch
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Kind Filter Chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip(title: "全部", isSelected: selectedKind == nil) {
                            selectedKind = nil
                        }
                        ForEach(MemoryKind.allCases) { kind in
                            filterChip(title: kind.displayName, isSelected: selectedKind == kind) {
                                selectedKind = kind
                            }
                        }
                    }
                }

                if filtered.isEmpty {
                    HCEmptyStateView(
                        icon: "brain.head.profile",
                        title: "没有匹配的记忆条目",
                        subtitle: "工作区记忆会在同一工作区的多个会话之间共享，沉淀事实、决策、经验与待办。",
                        actionTitle: "新增一条记忆"
                    ) {
                        showAddSheet = true
                    }
                } else {
                    ForEach(filtered) { item in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                HCStatusBadge(item.kind.displayName, tone: tone(for: item.kind))
                                Spacer()
                                Text("rev \(item.revision) · \(item.updatedAt?.prefix(10) ?? "")")
                                    .font(.caption2)
                                    .foregroundStyle(palette.textMuted)
                            }
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(palette.textPrimary)
                            Text(item.content)
                                .font(.caption)
                                .foregroundStyle(palette.textSecondary)
                                .lineSpacing(3)
                        }
                        .padding(14)
                        .hcPaperCard()
                        .contextMenu {
                            Button(role: .destructive) {
                                Task { await store.forgetMemory(item) }
                            } label: {
                                Label("遗忘此记忆", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
        }
        .background(palette.canvas.ignoresSafeArea())
        .navigationTitle("工作区记忆")
        .searchable(text: $searchQuery, prompt: "搜索事实、决策或经验…")
        .refreshable {
            if let wsJid = store.selectedWorkspaceJid {
                await store.refreshMemory(workspaceJid: wsJid, query: searchQuery.isEmpty ? nil : searchQuery)
            }
        }
        .task(id: store.selectedWorkspaceJid) {
            if let wsJid = store.selectedWorkspaceJid {
                await store.refreshMemory(workspaceJid: wsJid)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(palette.accent)
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    Picker("分类", selection: $newKind) {
                        ForEach(MemoryKind.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }
                    TextField("一句话标题", text: $newTitle)
                    TextField("详细说明", text: $newContent, axis: .vertical)
                        .lineLimit(3 ... 6)
                }
                .navigationTitle("新增记忆")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { showAddSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            let kind = newKind
                            let title = newTitle
                            let content = newContent
                            showAddSheet = false
                            newTitle = ""
                            newContent = ""
                            Task { await store.addMemory(kind: kind, title: title, content: content) }
                        }
                        .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? palette.onAccent : palette.textSecondary)
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(Capsule().fill(isSelected ? palette.accent : palette.surface))
        }
        .buttonStyle(.plain)
    }

    private func tone(for kind: MemoryKind) -> HCStatusTone {
        switch kind {
        case .fact: return .neutral
        case .decision: return .accent
        case .lesson: return .success
        case .openLoop: return .warning
        }
    }
}

struct WorkItemsStandaloneView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.hcPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if store.workItems.isEmpty {
                    HCEmptyStateView(
                        icon: "checklist",
                        title: "暂无工作项",
                        subtitle: "所有等待审批或后台执行中的工作项会在这里统一呈现。"
                    )
                } else {
                    ForEach(store.workItems) { item in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                Spacer()
                                HCStatusBadge(item.status, tone: item.status == "waiting_human" ? .warning : .accent, showDot: true)
                            }
                            if let summary = item.summary {
                                Text(summary)
                                    .font(.caption)
                                    .foregroundStyle(palette.textSecondary)
                            }
                            HStack {
                                Text(item.workspaceName ?? "工作区")
                                Spacer()
                                Text(item.updatedAt ?? "")
                            }
                            .font(.caption2)
                            .foregroundStyle(palette.textMuted)
                        }
                        .padding(14)
                        .hcPaperCard()
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
        }
        .background(palette.canvas.ignoresSafeArea())
        .navigationTitle("工作项队列")
        .refreshable { await store.refreshPlatformOverview() }
    }
}
