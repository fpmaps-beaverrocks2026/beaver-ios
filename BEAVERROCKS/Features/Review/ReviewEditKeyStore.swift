import CryptoKit
import Foundation
import Security

/// Stores one device-only credential per review, including the booth needed to find an unconfirmed write.
nonisolated struct ReviewEditKeyStore {
    let projectID: String

    private var service: String { "org.beaverrocks.review.edit-key.\(projectID)" }

    func reviewIDsByGame() throws -> [Int: String] {
        var query = itemQuery(service: service)
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        query[kSecReturnAttributes as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [:] }
        try check(status)
        guard let items = result as? [[String: Any]] else { throw ReviewSaveError.unknown }

        var ids: [Int: String] = [:]
        for item in items {
            guard let id = item[kSecAttrAccount as String] as? String,
                  let data = item[kSecAttrGeneric as String] as? Data,
                  let gameNo = Int(String(decoding: data, as: UTF8.self)),
                  ids.updateValue(id, forKey: gameNo) == nil else { throw ReviewSaveError.unknown }
        }
        return ids
    }

    func key(for reviewID: String) throws -> String? {
        try read(service: service, account: reviewID)
    }

    func reserveKey(for reviewID: String, gameNo: Int) throws -> String {
        if let key = try key(for: reviewID) { return key }
        let byteCount = 32
        var bytes = [UInt8](repeating: 0, count: byteCount)
        try check(SecRandomCopyBytes(kSecRandomDefault, byteCount, &bytes))
        let key = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        try write(key, service: service, account: reviewID, metadata: Data(String(gameNo).utf8))
        return key
    }

    func removeKey(for reviewID: String) throws {
        let status = SecItemDelete(itemQuery(service: service, account: reviewID) as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    func authorID(reusing legacyUID: String? = nil) throws -> String {
        let identityService = "org.beaverrocks.review.author.\(projectID)"
        let account = "device"
        let storedID = try read(service: identityService, account: account)
        if let storedID, legacyUID == nil || legacyUID == storedID { return storedID }

        let id = legacyUID ?? UUID().uuidString.lowercased()
        if storedID != nil {
            let status = SecItemUpdate(itemQuery(service: identityService, account: account) as CFDictionary,
                                       [kSecValueData as String: Data(id.utf8)] as CFDictionary)
            try check(status)
        } else {
            try write(id, service: identityService, account: account)
        }
        return id
    }

    static func hash(_ key: String) -> String {
        SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func itemQuery(service: String, account: String? = nil) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecUseDataProtectionKeychain as String: true,
        ]
        if let account { query[kSecAttrAccount as String] = account }
        return query
    }

    private func read(service: String, account: String) throws -> String? {
        var query = itemQuery(service: service, account: account)
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        guard let data = result as? Data else { throw ReviewSaveError.unknown }
        return String(decoding: data, as: UTF8.self)
    }

    private func write(_ value: String, service: String, account: String, metadata: Data? = nil) throws {
        var attributes = itemQuery(service: service, account: account)
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        attributes[kSecValueData as String] = Data(value.utf8)
        attributes[kSecAttrGeneric as String] = metadata
        try check(SecItemAdd(attributes as CFDictionary, nil))
    }

    private func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}
