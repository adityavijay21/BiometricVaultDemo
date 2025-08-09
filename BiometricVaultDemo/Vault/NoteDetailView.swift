import SwiftUI

/// NoteDetailView shows decrypted note content.
/// - meta: EncryptedNoteMeta to display
/// - onClose: called with true if the note was deleted, false otherwise
struct NoteDetailView: View {
    let meta: EncryptedNoteMeta
    var onClose: (Bool) -> Void

    @State private var titleText = ""
    @State private var bodyText = ""
    @State private var loading = true
    @State private var showDeleteConfirm = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if loading {
                    ProgressView("Decrypting…")
                        .progressViewStyle(CircularProgressViewStyle())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if let err = errorMessage {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundColor(.red)
                        Text(err).multilineTextAlignment(.center)
                    }
                    .padding()
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(titleText)
                                .font(.largeTitle)
                                .bold()
                            Text(meta.createdAt, style: .date)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Divider()
                            Text(bodyText)
                                .font(.body)
                                .padding(.top, 6)
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Secure Note")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        onClose(false)
                    }
                }
            }
            .confirmationDialog("Delete this note?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    onClose(true)
                }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear { decrypt() }
        }
    }

    private func decrypt() {
        loading = true
        errorMessage = nil

        Task.detached(priority: .userInitiated) {
            do {
                // NotesStore handles using BiometricVault session; it will throw if vault locked.
                let (t, b) = try NotesStore.shared.decryptNote(meta)
                await MainActor.run {
                    titleText = t
                    bodyText = b
                    loading = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    loading = false
                }
            }
        }
    }
}
