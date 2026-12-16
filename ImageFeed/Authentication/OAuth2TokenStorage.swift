import Foundation
import SwiftKeychainWrapper

final class OAuth2TokenStorage {
    static let shared = OAuth2TokenStorage()

    enum StorageError: Error {
        case invalidToken
        case saveFailed
        case removalFailed
    }

    private static let lock = NSLock()
    private let userDefaults: UserDefaults
    private let keychain: KeychainWrapper
    private let tokenKey = "bearerToken"

    init(
        userDefaults: UserDefaults = .standard,
        service: String = Bundle.main.bundleIdentifier ?? "com.frtank1.ImageFeed"
    ) {
        self.userDefaults = userDefaults
        keychain = KeychainWrapper(serviceName: service)
    }

    var token: String? {
        get { try? read() }
        set {
            if let newValue {
                try? store(newValue)
            } else {
                try? clear()
            }
        }
    }

    func read() throws -> String? {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        if let token = keychain.string(forKey: tokenKey), !token.isEmpty {
            userDefaults.removeObject(forKey: tokenKey)
            return token
        }
        guard let previous = userDefaults.string(forKey: tokenKey),
              !previous.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        try saveToKeychain(previous)
        return previous
    }

    func store(_ token: String) throws {
        guard !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw StorageError.invalidToken
        }
        Self.lock.lock()
        defer { Self.lock.unlock() }
        try saveToKeychain(token)
    }

    private func saveToKeychain(_ token: String) throws {
        guard keychain.set(token, forKey: tokenKey, withAccessibility: .whenUnlockedThisDeviceOnly) else {
            throw StorageError.saveFailed
        }
        userDefaults.removeObject(forKey: tokenKey)
    }

    func clear() throws {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        guard keychain.removeObject(forKey: tokenKey) || !keychain.hasValue(forKey: tokenKey) else {
            throw StorageError.removalFailed
        }
        userDefaults.removeObject(forKey: tokenKey)
    }
}
