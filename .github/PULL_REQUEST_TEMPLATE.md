## 变更说明

<!-- 简述本次 PR 解决的问题或新增的能力 -->

## 验证清单

- [ ] `swift test --package-path Packages/HappyClawKit` 通过
- [ ] `xcodegen generate --spec project.yml` 与 `xcodebuild test`（iOS 27.1+ SDK）通过
- [ ] 涉及 UI 改动时，已在常规 iPhone 与 iPhone Duo（折叠/展开）及亮暗模式下确认无异常
- [ ] 未包含任何个人配置（`Config.xcconfig`）、签名凭据或内网地址
