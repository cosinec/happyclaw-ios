import SwiftUI

@main
struct HappyClawApp: App {
    @State private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(store.accentTheme.color)
                .preferredColorScheme(store.colorSchemePreference.preferredColorScheme)
        }
    }
}
