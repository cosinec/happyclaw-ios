# Contributing to HappyClaw iOS

欢迎外部协作者和社区提交 Pull Request！

## 提交流程

1. Fork 本仓库，或作为被邀请的协作者从 `main` 切出新分支（`main` 开启分支保护，不允许直接 push）。
2. 安装依赖：需要 **Xcode 27.1+（iOS 27.1+ SDK）** 与 **XcodeGen**（`brew install xcodegen`）。
3. 本地运行全部单元测试与工程编译：

```bash
# 1. 核心协议包单测（macOS 直接秒跑）
swift test --package-path Packages/HappyClawKit

# 2. 生成工程并跑 iOS App 单元测试
xcodegen generate --spec project.yml
xcodebuild -project HappyClaw.xcodeproj -scheme HappyClaw \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  CODE_SIGNING_ALLOWED=NO test
```

4. 提交 Pull Request 到 `main`，确保以下两项 Required CI Checks 全部变绿：
   - `SwiftPM Unit Tests`
   - `Xcode 27 Build & iOS Tests`

## 工程红线

- **Liquid Glass 分层**：仅对悬浮控制层（Toolbar、Composer、浮层胶囊）应用 `.glassEffect()`，不要给消息正文或列表行堆叠玻璃；所有自定义玻璃表面必须尊重 `accessibilityReduceTransparency`。
- **iPhone Duo 适配**：禁止硬编码机型/像素宽高判断，统一用 `horizontalSizeClass`、`NavigationSplitView`、`.inspector`、`ConcentricRectangle` 适配 5.4″ 外屏与 7.6″ 展开内屏。
- **严禁提交敏感信息**：不要提交 `Config.xcconfig`、`.p8`、`.p12`、`.mobileprovision`、真实服务器地址或内网 IP（CI 会自动拦截）。
- **`.xcodeproj` 不入库**：所有工程配置变更请修改 `project.yml`。
