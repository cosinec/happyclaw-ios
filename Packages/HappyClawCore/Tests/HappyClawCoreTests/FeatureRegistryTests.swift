import Testing
@testable import HappyClawCore

@Suite("FeatureRegistry")
struct FeatureRegistryTests {
    @Test("All primary workflow tabs have registered Web mapping descriptors")
    func allTabsHaveRegisteredDescriptors() {
        for tab in AppTab.allCases where tab != .platform {
            #expect(FeatureRegistry.descriptor(for: tab) != nil)
        }
    }

    @Test("All platform destinations have unique registered descriptors")
    func allPlatformDestinationsHaveUniqueRegisteredDescriptors() {
        for destination in PlatformDestination.allCases {
            #expect(FeatureRegistry.descriptor(for: destination) != nil)
        }
        let ids = FeatureRegistry.allFeatures.map(\.id)
        #expect(ids.count == Set(ids).count)
    }

    @Test("Default appearance matches HappyClaw Web Claude terracotta theme")
    func defaultAppearanceMatchesHappyClawWebDefault() {
        let prefs = AppearancePreferences()
        #expect(prefs.colorScheme == .orange)
        #expect(prefs.appearanceMode == .system)
        #expect(prefs.useAnthropicSerif == false)
    }

    @Test("Demo fixtures cover every HappyClaw platform domain")
    func demoFixturesCoverAllCoreDomains() {
        #expect(!HappyClawFixtures.workspaces.isEmpty)
        #expect(!HappyClawFixtures.agentProfiles.isEmpty)
        #expect(!HappyClawFixtures.automations.isEmpty)
        #expect(!HappyClawFixtures.workItems.isEmpty)
        #expect(!HappyClawFixtures.memories.isEmpty)
        #expect(!HappyClawFixtures.skills.isEmpty)
        #expect(!HappyClawFixtures.mcpServers.isEmpty)
        #expect(!HappyClawFixtures.plugins.isEmpty)
        #expect(!HappyClawFixtures.channels.isEmpty)
    }
}
