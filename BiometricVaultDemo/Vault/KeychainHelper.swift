//
//  KeychainHelper.swift
//  BiometricVaultDemo
//
//  Created by Adi on 09/08/25.
//


import Foundation
import LocalAuthentication
import Security

final class KeychainHelper {
    func storeKey(_ key: Data, account: String, requireBiometrics: Bool) throws {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecValueData as String: key
        ]

        if requireBiometrics {
            let accessControl = SecAccessControlCreateWithFlags(
                nil,
                kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
                .biometryCurrentSet,
                nil
            )
            query[kSecAttrAccessControl as String] = accessControl
        }

        SecItemDelete(query as CFDictionary) // Remove old
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }

    func retrieveKey(account: String) throws -> Data {
        let context = LAContext()
        context.localizedReason = "Access your secure vault"

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecUseOperationPrompt as String: "Authenticate to unlock vault",
            kSecUseAuthenticationContext as String: context
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return data
    }
}
