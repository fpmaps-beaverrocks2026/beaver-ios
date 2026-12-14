import CryptoKit
import Foundation

nonisolated enum ReviewOwnership {
    static func isMine(
        documentID: String,
        editKeyHash: String?,
        localReceiptIDs: Set<String>,
        keychainKeys: [String: String]
    ) -> Bool {
        if localReceiptIDs.contains(documentID) { return true }
        guard let editKeyHash, let key = keychainKeys[documentID] else { return false }
        return hash(key) == editKeyHash
    }

    static func hash(_ key: String) -> String {
        SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
