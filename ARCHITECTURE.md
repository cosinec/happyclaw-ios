# HappyClaw iOS — Modular Architecture & Web-to-iOS Parity Guide

HappyClaw iOS is built as a **4-layer Swift 6 modular SwiftPM architecture** designed for parallel team development, native **iOS 26 Liquid Glass** aesthetics paired with **HappyClaw / Claude warm palettes**, and **1:1 parity with HappyClaw Web**.

## 1. Layer Architecture

```
App/Sources/HappyClawApp.swift          (Thin iOS entry shell)
        │
        ▼
Packages/HappyClawFeatures              (AppStore + Root Shell + Vertical Feature Slices)
   ├── Shell/                           HappyClawRootView, FloatingGlassTabBar
   ├── State/                           AppStore (@MainActor @Observable)
   └── Features/
       ├── Auth/                        ServerLoginView (2FA + Demo + Theme Preview)
       ├── Chat/                        ChatFeatureView, GlassChatComposer, SessionInspectorSheet
       ├── Workspaces/                  WorkspacesFeatureView (Host/Container + Multi-session)
       ├── Agents/                      AgentsFeatureView (AgentProfile 4-section prompt viewer)
       ├── Automations/                 AutomationsFeatureView (Cron/Interval/Once + WorkItems)
       └── Platform/                    PlatformHubView + 11 secondary Web-parity views
        │
        ├──────────────────────────────┬──────────────────────────────┐
        ▼                              ▼                              ▼
Packages/HappyClawDesignSystem  Packages/HappyClawCore         Packages/HappyClawKit
├── HappyClawDesignTokens       ├── FeatureRegistry            ├── HappyClawAPIClient (+Platform)
│   (RGB tokens + WCAG check)   │   (1:1 Web ↔ iOS map)        ├── HappyClawWebSocket
└── HappyClawDesignSystem       └── HappyClawFixtures          ├── Models + PlatformModels
    (Liquid Glass + Paper UI)       (Demo / Preview data)      ├── StreamSteps + SessionOrdering
                                                               └── KeychainStore
```

### Dependency Rules (Strict One-Way DAG)
1. **`HappyClawKit`**: Pure Foundation / Networking / Codable models. Never imports SwiftUI.
2. **`HappyClawCore`**: Depends only on `HappyClawKit`. Holds `FeatureRegistry`, `AppearancePreferences`, `AppTab`, `PlatformDestination`, and `HappyClawFixtures`. Never imports SwiftUI.
3. **`HappyClawDesignSystem`**:
   - Target `HappyClawDesignTokens`: Pure Swift RGB color tokens (`orange` Claude Warm Terracotta `#FAF9F5`/`#C96442`, `teal` HappyClaw Classic `#F8FAFC`/`#0D9488`, `neutral` Monochrome `#FAFAFA`/`#18181B`) + WCAG 2.1 contrast assertions.
   - Target `HappyClawDesignSystem`: SwiftUI theme container (`@Environment(\.hcPalette)`), `.hcLiquidGlass(...)` (uses iOS 26 native `.glassEffect(.regular.interactive(), in:)` on Xcode 27 / iOS 26+ SDK with automatic `.ultraThinMaterial` and `accessibilityReduceTransparency` fallbacks), `.hcPaperCard(...)`, and reusable primitives.
4. **`HappyClawFeatures`**: Vertical feature slices organized by HappyClaw Web domain. All UI and state live here so the entire app compiles & type-checks under Swift 6 via `swift build` even without opening Xcode.

## 2. Visual Philosophy: Liquid Glass + Warm Paper

- **Floating Chrome Only**: iOS 26 Liquid Glass (`.hcLiquidGlass`) is strictly reserved for floating navigation & control layers — top workspace capsule, circular toolbar actions, floating composer, floating 5-tab bar, and toast banners.
- **Warm Paper Reading Surfaces**: Long-form AI prose, thinking/tool step disclosures, workspace cards, and platform forms sit on low-glare warm paper surfaces (`.hcPaperCard()`), avoiding glass-on-glass muddiness.
- **Official Web-Synced Palettes**:
  - **Claude 暖陶土 (`orange`, default)**: Canvas `#FAF9F5` / `#191815`, Accent `#C96442` / `#D97757`, optional Claude serif reading typography.
  - **HappyClaw 翡翠青 (`teal`)**: Canvas `#F8FAFC` / `#0F172A`, Accent `#0D9488` / `#2DD4BF`.
  - **极简石墨 (`neutral`)**: Canvas `#FAFAFA` / `#0A0A0A`, Accent `#18181B` / `#F4F4F5`.

## 3. 1:1 Web-to-iOS Feature Parity Map

Every HappyClaw Web route is registered in `Packages/HappyClawCore/Sources/HappyClawCore/FeatureRegistry.swift` and can also be inspected live in-app under **平台 → 官网能力映射表**:

| Category | Web Route | Web Page | API Prefix | iOS Entry |
| --- | --- | --- | --- | --- |
| 核心工作流 | `/chat` | `ChatPage.tsx` | `/api/groups, /ws` | Tab `chat` (`ChatFeatureView`) |
| 核心工作流 | `/workspaces` | `WorkspacesPage.tsx` | `/api/groups` | Tab `workspaces` (`WorkspacesFeatureView`) |
| 核心工作流 | `/agents` | `AgentsPage.tsx` | `/api/agent-profiles` | Tab `agents` (`AgentsFeatureView`) |
| 核心工作流 | `/automations` | `TasksPage.tsx` | `/api/automations` | Tab `automations` (`AutomationsFeatureView`) |
| 知识与任务 | `/memory` | `MemoryPage.tsx` | `/api/memory` | `PlatformDestination.memory` |
| 知识与任务 | `/work-items` | `WorkItemsPage.tsx` | `/api/work-items` | `PlatformDestination.workItems` |
| 扩展能力 | `/skills` | `SkillsPage.tsx` | `/api/skills` | `PlatformDestination.skills` |
| 扩展能力 | `/mcp-servers` | `McpServersPage.tsx` | `/api/mcp-servers` | `PlatformDestination.mcpServers` |
| 扩展能力 | `/plugins` | `PluginsPage.tsx` | `/api/plugins` | `PlatformDestination.plugins` |
| 扩展能力 | `/channels` | `ChannelsPage.tsx` | `/api/channels` | `PlatformDestination.channels` |
| 可观测性 | `/usage` | `UsagePage.tsx` | `/api/usage, /api/billing` | `PlatformDestination.usage` |
| 可观测性 | `/monitor` | `MonitorPage.tsx` | `/api/status` | `PlatformDestination.monitor` |
| 个性化与系统 | `/settings/appearance` | `AppearanceSettings.tsx` | 本地持久化 | `PlatformDestination.appearance` |
| 个性化与系统 | `/settings` | `SettingsPage.tsx` | `/api/auth, /api/config` | `PlatformDestination.settings` |
| 个性化与系统 | `/parity` | `FeatureRegistry.swift` | 1:1 映射注册表 | `PlatformDestination.webParityRegistry` |

## 4. Adding a New HappyClaw Web Feature to iOS (3-Step SOP)

When HappyClaw Web ships a new page or capability, any engineer can map it cleanly into iOS with minimal merge conflicts:

1. **Data & API (`Packages/HappyClawKit`)**:
   - Add `Codable & Sendable & Identifiable` model(s) in `PlatformModels.swift` (or a new `<Domain>Models.swift`).
   - Add typed endpoint methods in `HappyClawAPIClient+Platform.swift` (or `<Domain>API.swift`) and add decoding tests in `HappyClawKitTests`.
2. **Register Parity (`Packages/HappyClawCore`)**:
   - Add a `PlatformDestination` case (or `AppTab`) and append a `WebFeatureDescriptor` to `FeatureRegistry.allFeatures` with `webRoute`, `webPageFile`, and `apiPrefix`.
   - Add realistic demo items to `HappyClawFixtures.swift`.
   - `FeatureRegistryTests` automatically verifies every destination is registered and unique.
3. **Build the Feature View (`Packages/HappyClawFeatures`)**:
   - Create a dedicated view under `Features/<Domain>/` using `@Environment(\.hcPalette)` and `.hcPaperCard()` / `.hcLiquidGlass(...)`.
   - Wire its state/actions into `AppStore` and switch on the new destination inside `PlatformHubView.destinationView(for:)`.
   - Run local verification:
     ```bash
     swift test --package-path Packages/HappyClawKit
     swift test --package-path Packages/HappyClawCore
     swift test --package-path Packages/HappyClawDesignSystem
     swift build --package-path Packages/HappyClawFeatures
     xcodegen generate --spec project.yml
     ```
