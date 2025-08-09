import Foundation
import LocalAuthentication
import Security
import CryptoKit

final class BiometricVault {
    static let shared = BiometricVault()

    private init() {}

    private let keychainAccount = "com.adityavijay.vault.masterkey.v1"
    private var sessionKey: Data? = nil
    private var sessionTimer: Timer?

    // Session TTL in seconds (after successful biometric unlock)
    private let sessionTTL: TimeInterval = 120 // 2 minutes

    // MARK: - Public

    /// Checks if biometrics available on device
    func biometricAvailability() -> (available: Bool, type: LABiometryType) {
        let ctx = LAContext()
        var err: NSError?
        let ok = ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
        return (ok, ok ? ctx.biometryType : .none)
    }

    /// Create a new random AES key and store it in Keychain protected by biometry.
    /// If key already exists it will be overwritten.
    func setupVault(completion: @escaping (Result<Void, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let key = try self.generateRandomKey()
                try self.storeKeyInKeychain(keyData: key)
                self.zeroOut(data: key)
                DispatchQueue.main.async { completion(.success(())) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    /// Unlocks vault via Face ID / Touch ID and caches key in memory for sessionTTL seconds
    func unlockVault(reason: String = "Unlock your secure notes", completion: @escaping (Result<Void, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let key = try self.retrieveKeyFromKeychainWithBiometry(prompt: reason)
                self.setSessionKey(key)
                self.zeroOut(data: key)
                DispatchQueue.main.async { completion(.success(())) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    /// Returns whether a session key is currently available (unlocked)
    func isUnlocked() -> Bool {
        return sessionKey != nil
    }

    /// Lock the session immediately (zero session key)
    func lockSession() {
        invalidateSessionTimer()
        if let s = sessionKey {
            zeroOut(data: s)
            sessionKey = nil
        }
    }

    /// Encrypt data. Requires session (will attempt to unlock if session not present).
    /// Use encrypt(note:) from NotesStore for higher-level usage.
    func encrypt(plaintext: Data) throws -> Data {
        if sessionKey == nil {
            throw VaultError.sessionLocked
        }
        let key = SymmetricKey(data: sessionKey!)
        let sealed = try AES.GCM.seal(plaintext, using: key)
        return sealed.combined!
    }

    /// Decrypt data. Requires session unlocked.
    func decrypt(ciphertextCombined: Data) throws -> Data {
        if sessionKey == nil {
            throw VaultError.sessionLocked
        }
        let key = SymmetricKey(data: sessionKey!)
        let box = try AES.GCM.SealedBox(combined: ciphertextCombined)
        return try AES.GCM.open(box, using: key)
    }

    // MARK: - Private / Keychain

    private func generateRandomKey() throws -> Data {
        var bytes = Data(count: 32)
        let status = bytes.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 32, $0.baseAddress!) }
        guard status == errSecSuccess else { throw VaultError.randomFailed }
        return bytes
    }

    private func storeKeyInKeychain(keyData: Data) throws {
        // remove existing
        let deleteQuery: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                         kSecAttrAccount as String: keychainAccount]
        SecItemDelete(deleteQuery as CFDictionary)

        let access = SecAccessControlCreateWithFlags(kCFAllocatorDefault,
                                                     kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                     .biometryCurrentSet,
                                                     nil)
        guard let sac = access else { throw VaultError.accessControlFailed }

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: keychainAccount,
            kSecValueData as String: keyData,
            kSecAttrAccessControl as String: sac,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUIAllow
        ]
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else { throw VaultError.keychainError(status) }
    }

    private func retrieveKeyFromKeychainWithBiometry(prompt: String) throws -> Data {
        let ctx = LAContext()
        ctx.interactionNotAllowed = false

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseOperationPrompt as String: prompt,
            kSecUseAuthenticationContext as String: ctx
        ]
        var out: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &out)
        if status == errSecUserCanceled { throw VaultError.userCancelled }
        guard status == errSecSuccess, let data = out as? Data else {
            throw VaultError.keychainError(status)
        }
        return data
    }

    // MARK: - Session helpers
    private func setSessionKey(_ data: Data) {
        // zero existing
        if let s = sessionKey { zeroOut(data: s) }
        sessionKey = data
        startSessionTimer()
    }

    private func startSessionTimer() {
        invalidateSessionTimer()
        DispatchQueue.main.async {
            self.sessionTimer = Timer.scheduledTimer(withTimeInterval: self.sessionTTL, repeats: false) { [weak self] _ in
                self?.lockSession()
            }
        }
    }

    private func invalidateSessionTimer() {
        DispatchQueue.main.async {
            self.sessionTimer?.invalidate()
            self.sessionTimer = nil
        }
    }

    private func zeroOut(data: Data) {
        var d = data
        d.resetBytes(in: 0..<d.count)
    }

    // MARK: - Errors
    enum VaultError: LocalizedError {
        case randomFailed
        case accessControlFailed
        case keychainError(OSStatus)
        case userCancelled
        case sessionLocked

        var errorDescription: String? {
            switch self {
            case .randomFailed: return "Unable to generate secure key."
            case .accessControlFailed: return "Unable to create access control for Keychain."
            case .keychainError(let s): return "Keychain error: \(s)."
            case .userCancelled: return "Authentication cancelled by user."
            case .sessionLocked: return "Vault is locked — unlock first."
            }
        }
    }
}
