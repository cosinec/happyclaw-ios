import Foundation
import Security

public struct ServerCredentials: Codable, Sendable, Equatable {
    public let serverURL: String
    public let username: String
    public let sessionToken: String

    public init(serverURL: String, username: String, sessionToken: String) {
        self.serverURL = serverURL
        self.username = username
        self.sessionToken = sessionToken
    }
}

public protocol CredentialStoring: Sendable {
    func save(_ credentials: ServerCredentials) throws
    func load() -> ServerCredentials?
    func clear()
}

public final class KeychainStore: CredentialStoring, Sendable {
    private let service: String
    private let account = "happyclaw.primary.credentials"

    public init(service: String = "io.happyclaw.ios") {
        self.service = service
    }

    public func save(_ credentials: ServerCredentials) throws {
        let data = try JSONEncoder().encode(credentials)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)

        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }

    public func load() -> ServerCredentials? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return try? JSONDecoder().decode(ServerCredentials.self, from: data)
    }

    public func clear() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
