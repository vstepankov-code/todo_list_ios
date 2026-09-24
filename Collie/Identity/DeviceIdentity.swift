import Foundation

enum DeviceIdentity {
    private static let service = "ru.smrtch.collie.device"
    private static let account = "device-id"
    private static let cloudKey = "device_id"

    static func id() -> String {
        if let existing = keychain() ?? cloud() ?? file(), !existing.isEmpty {
            persist(existing)
            return existing
        }
        let minted = UUID().uuidString.lowercased()
        persist(minted)
        return minted
    }

    private static func persist(_ id: String) {
        writeKeychain(id)
        writeFile(id)
        NSUbiquitousKeyValueStore.default.set(id, forKey: cloudKey)
    }

    private static func keychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty
        else { return nil }
        return value
    }

    private static func writeKeychain(_ id: String) {
        let data = Data(id.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let update = [kSecValueData as String: data]
        if SecItemUpdate(query as CFDictionary, update as CFDictionary) == errSecSuccess {
            return
        }
        var insert = query
        insert[kSecValueData as String] = data
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(insert as CFDictionary, nil)
    }

    private static func cloud() -> String? {
        let store = NSUbiquitousKeyValueStore.default
        store.synchronize()
        let value = store.string(forKey: cloudKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return value?.isEmpty == false ? value : nil
    }

    private static func file() -> String? {
        guard let url = fileURL(),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return nil }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private static func writeFile(_ id: String) {
        guard let url = fileURL() else { return }
        try? id.write(to: url, atomically: true, encoding: .utf8)
    }

    private static func fileURL() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let folder = base.appendingPathComponent("Collie", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("device-id.txt")
    }
}
