import Foundation
import Testing
@testable import HappyClawKit

private final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

@Suite("HappyClawAPIClient", .serialized)
struct HappyClawAPIClientTests {
    private func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: config)
    }

    private func jsonResponse(url: URL, status: Int = 200, body: String) -> (HTTPURLResponse, Data) {
        let resp = HTTPURLResponse(
            url: url,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )!
        return (resp, Data(body.utf8))
    }

    @Test("Login sends X-HappyClaw-Client: ios and stores Bearer token for subsequent requests")
    func loginAndAuthenticatedMe() async throws {
        let baseURL = URL(string: "https://claw.example.com")!
        let client = HappyClawAPIClient(baseURL: baseURL, session: makeSession())

        MockURLProtocol.handler = { req in
            switch req.url?.path {
            case "/api/auth/login":
                #expect(req.value(forHTTPHeaderField: "X-HappyClaw-Client") == "ios")
                return self.jsonResponse(
                    url: req.url!,
                    body: """
                    {
                      "success": true,
                      "session_token": "tok123.sig456",
                      "user": { "id": "u1", "username": "alice", "display_name": "Alice", "role": "admin", "status": "active" }
                    }
                    """
                )
            case "/api/auth/me":
                #expect(req.value(forHTTPHeaderField: "Authorization") == "Bearer tok123.sig456")
                return self.jsonResponse(
                    url: req.url!,
                    body: """
                    {
                      "user": { "id": "u1", "username": "alice", "display_name": "Alice", "role": "admin", "status": "active" },
                      "deploymentMode": "single_user_host"
                    }
                    """
                )
            case "/api/auth/logout":
                #expect(req.value(forHTTPHeaderField: "Authorization") == "Bearer tok123.sig456")
                return self.jsonResponse(url: req.url!, body: #"{"success":true}"#)
            default:
                Issue.record("Unexpected path: \(req.url?.path ?? "nil")")
                return self.jsonResponse(url: req.url!, status: 404, body: #"{"error":"not found"}"#)
            }
        }

        let outcome = try await client.login(username: "alice", password: "Password123!")
        guard case let .authenticated(user, token) = outcome else {
            Issue.record("Expected authenticated outcome")
            return
        }
        #expect(user.username == "alice")
        #expect(token == "tok123.sig456")

        let me = try await client.me()
        #expect(me.user.displayName == "Alice")
        #expect(me.deploymentMode == "single_user_host")

        try await client.logout()
        let cleared = await client.currentSessionToken()
        #expect(cleared == nil)
    }

    @Test("Login handles MFA challenge and verifies second factor")
    func loginTwoFactorFlow() async throws {
        let baseURL = URL(string: "https://claw.example.com")!
        let client = HappyClawAPIClient(baseURL: baseURL, session: makeSession())

        MockURLProtocol.handler = { req in
            switch req.url?.path {
            case "/api/auth/login":
                return self.jsonResponse(
                    url: req.url!,
                    body: #"{"mfa_required":true,"challenge":"chal-xyz"}"#
                )
            case "/api/auth/login/2fa":
                #expect(req.value(forHTTPHeaderField: "X-HappyClaw-Client") == "ios")
                return self.jsonResponse(
                    url: req.url!,
                    body: """
                    {
                      "success": true,
                      "session_token": "mfa-tok.sig",
                      "user": { "id": "u2", "username": "bob", "role": "member", "status": "active" }
                    }
                    """
                )
            default:
                return self.jsonResponse(url: req.url!, status: 404, body: "{}")
            }
        }

        let outcome = try await client.login(username: "bob", password: "Password123!")
        guard case let .mfaRequired(challenge) = outcome else {
            Issue.record("Expected mfaRequired")
            return
        }
        #expect(challenge == "chal-xyz")

        let (user, token) = try await client.verifyTwoFactor(challenge: challenge, code: "123456")
        #expect(user.username == "bob")
        #expect(token == "mfa-tok.sig")
    }

    @Test("Login fails clearly when backend omits session_token")
    func loginWithoutBearerSupportThrows() async {
        let baseURL = URL(string: "https://claw.example.com")!
        let client = HappyClawAPIClient(baseURL: baseURL, session: makeSession())

        MockURLProtocol.handler = { req in
            self.jsonResponse(
                url: req.url!,
                body: #"{"success":true,"user":{"id":"u1","username":"alice","role":"admin","status":"active"}}"#
            )
        }

        do {
            _ = try await client.login(username: "alice", password: "Password123!")
            Issue.record("Expected missingSessionToken error")
        } catch let error as HappyClawAPIError {
            guard case .missingSessionToken = error else {
                Issue.record("Expected .missingSessionToken, got \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Workspaces sort home first, and 401 maps to unauthorized")
    func workspacesSortingAndUnauthorized() async throws {
        let baseURL = URL(string: "https://claw.example.com")!
        let client = HappyClawAPIClient(baseURL: baseURL, sessionToken: "tok.sig", session: makeSession())

        MockURLProtocol.handler = { req in
            if req.url?.path == "/api/groups" {
                return self.jsonResponse(
                    url: req.url!,
                    body: """
                    {
                      "groups": {
                        "web:proj": { "name": "Project", "folder": "proj", "is_my_home": false, "lastMessageTime": "2026-12-05T10:00:00Z" },
                        "web:home": { "name": "Home", "folder": "main", "is_my_home": true, "lastMessageTime": "2026-12-04T10:00:00Z" }
                      }
                    }
                    """
                )
            }
            return self.jsonResponse(url: req.url!, status: 401, body: #"{"error":"Unauthorized"}"#)
        }

        let workspaces = try await client.fetchWorkspaces()
        #expect(workspaces.map(\.jid) == ["web:home", "web:proj"])

        do {
            _ = try await client.me()
            Issue.record("Expected unauthorized")
        } catch let error as HappyClawAPIError {
            guard case .unauthorized = error else {
                Issue.record("Expected .unauthorized, got \(error)")
                return
            }
        }
    }
}
