//
//  SecureNote.swift
//  BiometricVaultDemo
//
//  Created by Adi on 09/08/25.
//


import Foundation
import CryptoKit

struct SecureNote: Identifiable, Codable {
    let id: UUID
    var title: String
    var encryptedContent: Data
    var createdAt: Date

    init(id: UUID = UUID(), title: String, content: String, encryptionKey: SymmetricKey) throws {
        self.id = id
        self.title = title
        self.encryptedContent = try SecureNote.encrypt(content, with: encryptionKey)
        self.createdAt = Date()
    }

    func decryptedContent(using key: SymmetricKey) throws -> String {
        try SecureNote.decrypt(encryptedContent, with: key)
    }

    private static func encrypt(_ content: String, with key: SymmetricKey) throws -> Data {
        let data = Data(content.utf8)
        let sealedBox = try AES.GCM.seal(data, using: key)
        return sealedBox.combined!
    }

    private static func decrypt(_ encryptedData: Data, with key: SymmetricKey) throws -> String {
        let sealedBox = try AES.GCM.SealedBox(combined: encryptedData)
        let decryptedData = try AES.GCM.open(sealedBox, using: key)
        return String(decoding: decryptedData, as: UTF8.self)
    }
}
