import SwiftUI

struct SettingsSheetView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            Form {
                Section("连接") {
                    LabeledContent("模式", value: store.isDemoMode ? "本地演示" : "真实服务")
                    if !store.serverURLString.isEmpty {
                        LabeledContent("服务器", value: store.serverURLString)
                    }
                    if let user = store.currentUser {
                        LabeledContent("账号", value: user.displayName ?? user.username)
                    }
                    LabeledContent("WebSocket", value: store.wsConnected ? "已连接" : "未连接")
                }

                Section("外观（对齐 HappyClaw 配色）") {
                    Picker("主题色", selection: $bindableStore.accentTheme) {
                        ForEach(HappyClawAccentTheme.allCases) { theme in
                            Text(theme.label).tag(theme)
                        }
                    }

                    Picker("明暗模式", selection: $bindableStore.colorSchemePreference) {
                        ForEach(HappyClawColorSchemePreference.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        Task { await store.signOut() }
                    } label: {
                        Text(store.isDemoMode ? "退出演示模式" : "退出登录")
                    }
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        store.showSettings = false
                    }
                }
            }
        }
    }
}
