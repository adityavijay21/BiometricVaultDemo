
import Foundation
import SwiftUI

/// Minimal encrypted note metadata
struct EncryptedNoteMeta: Codable, Identifiable {
    var id: String
    var title: String
    var filename: String
    var createdAt: Date
}

final class NotesStore: ObservableObject {
    static let shared = NotesStore()
    private init() {
        loadMetadata()
    }

    @Published private(set) var notesMeta: [EncryptedNoteMeta] = []
    private let metaKey = "com.adityavijay.vault.notes.meta"
    private let notesDirName = "EncryptedNotes"

    private var notesURL: URL {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent(notesDirName)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    // MARK: - Metadata
    private func saveMetadata() {
        if let data = try? JSONEncoder().encode(notesMeta) {
            UserDefaults.standard.setValue(data, forKey: metaKey)
        }
    }

    private func loadMetadata() {
        guard let data = UserDefaults.standard.data(forKey: metaKey),
              let arr = try? JSONDecoder().decode([EncryptedNoteMeta].self, from: data) else {
            notesMeta = []
            return
        }
        notesMeta = arr.sorted { $0.createdAt > $1.createdAt }
    }

    // MARK: - CRUD
    /// Create and store an encrypted note (requires unlocked vault session)
    func createNote(title: String, body: String) throws {
        guard BiometricVault.shared.isUnlocked() else { throw NotesError.vaultLocked }
        let plain = try JSONEncoder().encode(["title": title, "body": body])
        let cipher = try BiometricVault.shared.encrypt(plaintext: plain)
        let filename = UUID().uuidString + ".enc"
        let url = notesURL.appendingPathComponent(filename)
        try cipher.write(to: url, options: .atomic)
        let meta = EncryptedNoteMeta(id: UUID().uuidString, title: title, filename: filename, createdAt: Date())
        notesMeta.insert(meta, at: 0)
        saveMetadata()
    }

    /// Decrypt a note (returns title and body)
    func decryptNote(_ meta: EncryptedNoteMeta) throws -> (title: String, body: String) {
        guard BiometricVault.shared.isUnlocked() else { throw NotesError.vaultLocked }
        let url = notesURL.appendingPathComponent(meta.filename)
        let cipher = try Data(contentsOf: url)
        let plain = try BiometricVault.shared.decrypt(ciphertextCombined: cipher)
        let decoded = try JSONDecoder().decode([String: String].self, from: plain)
        return (decoded["title"] ?? "<no title>", decoded["body"] ?? "")
    }

    func deleteNote(_ meta: EncryptedNoteMeta) {
        let url = notesURL.appendingPathComponent(meta.filename)
        try? FileManager.default.removeItem(at: url)
        notesMeta.removeAll { $0.id == meta.id }
        saveMetadata()
    }

    // MARK: - Utilities
    func clearAllNotes() {
        for meta in notesMeta {
            let url = notesURL.appendingPathComponent(meta.filename)
            try? FileManager.default.removeItem(at: url)
        }
        notesMeta.removeAll()
        saveMetadata()
    }

    enum NotesError: LocalizedError {
        case vaultLocked
        var errorDescription: String? {
            switch self {
            case .vaultLocked: return "Unlock the vault with Face ID to access notes."
            }
        }
    }
}
