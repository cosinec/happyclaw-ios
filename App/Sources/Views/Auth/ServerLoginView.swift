import SwiftUI

struct ServerLoginView: View {
    @Environment(AppStore.self) private var store
    @State private var serverURL: String = ""
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var mfaCode: String = ""

    private var isLoading: Bool {
        store.connectionState == .authenticating
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    store.accentTheme.color.opacity(0.18),
                    Color(.systemBackground),
                    Color(.secondarySystemBackground),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 10) {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 46))
                            .foregroundStyle(store.accentTheme.color)
                            .padding(18)
                            .liquidGlass(in: Circle(), tint: store.accentTheme.color.opacity(0.25), interactive: false)

                        Text("HappyClaw")
                            .font(.largeTitle.bold())
                        Text("连接你的自托管 Agent 工作台")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 36)

                    VStack(spacing: 14) {
                        if store.mfaChallenge == nil {
                            labeledField(title: "服务器地址", icon: "globe") {
                                TextField("https://happyclaw.example.com", text: $serverURL)
                                    .keyboardType(.URL)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            }

                            labeledField(title: "用户名", icon: "person") {
                                TextField("admin", text: $username)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            }

                            labeledField(title: "密码", icon: "lock") {
                                SecureField("输入密码", text: $password)
                            }
                        } else {
                            labeledField(title: "二次验证（TOTP / 恢复码）", icon: "key.shield") {
                                TextField("6 位验证码或恢复码", text: $mfaCode)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            }
                        }

                        if let error = store.authError {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        GlassEffectContainer(spacing: 12) {
                            VStack(spacing: 10) {
                                Button {
                                    Task {
                                        if store.mfaChallenge != nil {
                                            await store.submitTwoFactor(code: mfaCode)
                                        } else {
                                            await store.signIn(
                                                serverURL: serverURL,
                                                username: username,
                                                password: password
                                            )
                                        }
                                    }
                                } label: {
                                    HStack {
                                        if isLoading {
                                            ProgressView()
                                                .controlSize(.small)
                                        }
                                        Text(store.mfaChallenge == nil ? "连接并登录" : "验证并登录")
                                            .fontWeight(.semibold)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                }
                                .buttonStyle(.glassProminent)
                                .disabled(isLoading || (store.mfaChallenge == nil ? (serverURL.isEmpty || username.isEmpty || password.isEmpty) : mfaCode.isEmpty))

                                Button {
                                    store.enterDemoMode()
                                } label: {
                                    Label("进入本地演示模式（预览 Liquid Glass & Duo）", systemImage: "rectangle.split.2x1")
                                        .font(.subheadline.weight(.medium))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                }
                                .buttonStyle(.glass)
                            }
                        }
                        .padding(.top, 6)
                    }
                    .padding(20)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 22), isUniform: true)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                    .frame(maxWidth: 460)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
        }
        .onAppear {
            if serverURL.isEmpty {
                serverURL = store.serverURLString
            }
        }
    }

    private func labeledField<Content: View>(
        title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            content()
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground))
                )
        }
    }
}
