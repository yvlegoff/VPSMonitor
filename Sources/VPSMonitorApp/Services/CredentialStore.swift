import Foundation
import Security

enum CredentialStoreError: Error {
    case notFound
    case unexpectedStatus(OSStatus)
}

/// Thin Keychain wrapper. Secrets (agent bearer tokens, SSH key passphrases)
/// live only here — never in UserDefaults, never in a Codable model, never logged.
/// @unchecked Sendable: only stored state is an immutable `let service`; every
/// method is a stateless call into the Keychain APIs.
final class CredentialStore: @unchecked Sendable {
    private let service: String

    init(service: String = "com.vpsmonitor.credentials") {
        self.service = service
    }

    func saveSecret(_ value: String, for key: String) throws {
        let data = Data(value.utf8)
        var query = baseQuery(for: key)
        query[kSecValueData as String] = data

        let status = SecItemAdd(query as CFDictionary, nil)
        if status == errSecDuplicateItem {
            let attributesToUpdate = [kSecValueData as String: data]
            let updateStatus = SecItemUpdate(baseQuery(for: key) as CFDictionary, attributesToUpdate as CFDictionary)
            guard updateStatus == errSecSuccess else { throw CredentialStoreError.unexpectedStatus(updateStatus) }
            return
        }
        guard status == errSecSuccess else { throw CredentialStoreError.unexpectedStatus(status) }
    }

    func readSecret(for key: String) throws -> String {
        var query = baseQuery(for: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess else {
            throw status == errSecItemNotFound ? CredentialStoreError.notFound : CredentialStoreError.unexpectedStatus(status)
        }
        guard let data = item as? Data, let value = String(data: data, encoding: .utf8) else {
            throw CredentialStoreError.notFound
        }
        return value
    }

    func deleteSecret(for key: String) throws {
        let status = SecItemDelete(baseQuery(for: key) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw CredentialStoreError.unexpectedStatus(status)
        }
    }

    private func baseQuery(for key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
    }
}
