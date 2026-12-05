import HappyClawKit
import Testing
@testable import HappyClaw

@Suite("AppStore")
@MainActor
struct AppStoreTests {
    @Test("Demo mode populates workspaces, pinned sessions, files, and context usage")
    func demoModeBootstrapsState() {
        let store = AppStore()
        store.enterDemoMode()

        #expect(store.isDemoMode == true)
        #expect(store.workspaces.count == 2)
        #expect(store.selectedWorkspace != nil)
        #expect(store.selectedSession != nil)
        #expect(!store.activeMessages.isEmpty)
        #expect(!store.activeFiles.isEmpty)
        #expect(store.activeContextUsage?.percentage != nil)
    }

    @Test("Creating a session and signing out updates store cleanly")
    func createSessionAndSignOut() async throws {
        let store = AppStore()
        store.enterDemoMode()
        let wsJid = try #require(store.selectedWorkspaceJid)
        let beforeCount = store.sessionsByWorkspace[wsJid]?.count ?? 0

        await store.createSession(in: wsJid)
        let afterCount = store.sessionsByWorkspace[wsJid]?.count ?? 0
        #expect(afterCount == beforeCount + 1)

        await store.signOut()
        #expect(store.connectionState == .signedOut)
        #expect(store.workspaces.isEmpty)
        #expect(store.selectedSessionId == nil)
    }

    @Test("Theme preferences map accurately to ColorScheme")
    func themePreferenceMapping() {
        #expect(HappyClawColorSchemePreference.system.preferredColorScheme == nil)
        #expect(HappyClawColorSchemePreference.light.preferredColorScheme == .light)
        #expect(HappyClawColorSchemePreference.dark.preferredColorScheme == .dark)
        #expect(HappyClawAccentTheme.allCases.count == 3)
    }
}
