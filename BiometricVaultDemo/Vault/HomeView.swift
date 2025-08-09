import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: NotesStore
    @State private var showingAdd = false
    @State private var showingNote: EncryptedNoteMeta?
    @State private var statusMessage = "Welcome to Secure Notes"
    @State private var unlocked = BiometricVault.shared.isUnlocked()
    @Namespace private var animation

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(.systemBackground),
                        Color(.init(white: 0.98, alpha: 1.0))
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 18) {
                    header

                    if store.notesMeta.isEmpty {
                        Spacer()
                        vaultEmpty
                        Spacer()
                    } else {
                        list
                    }

                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Secure Vault")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: onLockUnlock) {
                        Label(
                            unlocked ? "Lock" : "Unlock",
                            systemImage: unlocked ? "lock.fill" : "lock.open"
                        )
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddNoteView { title, body in
                    Task {
                        do {
                            try store.createNote(title: title, body: body)
                            statusMessage = "Note saved securely"
                            showingAdd = false
                        } catch {
                            statusMessage = error.localizedDescription
                        }
                    }
                }
            }
            .onAppear {
                unlocked = BiometricVault.shared.isUnlocked()
            }
            .onReceive(
                NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            ) { _ in
                unlocked = BiometricVault.shared.isUnlocked()
            }
            .fullScreenCover(item: $showingNote) { meta in
                NoteDetailView(meta: meta) { shouldDelete in
                    if shouldDelete {
                        store.deleteNote(meta)
                    }
                    showingNote = nil
                }
            }
        }
    }

    // MARK: - Subviews

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("Secure Vault")
                    .font(.title)
                    .fontWeight(.semibold)
                Text(statusMessage)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
            ZStack {
                Circle()
                    .fill(unlocked ? Color.green.opacity(0.2) : Color.gray.opacity(0.1))
                    .frame(width: 64, height: 64)
                    .matchedGeometryEffect(id: "lock", in: animation)
                Image(systemName: unlocked ? "lock.open.fill" : "lock.fill")
                    .font(.title2)
                    .foregroundColor(unlocked ? .green : .gray)
            }
        }
        .padding(.vertical, 6)
    }

    private var vaultEmpty: some View {
        VStack(spacing: 18) {
            Image(systemName: "note.text")
                .font(.system(size: 56))
                .foregroundStyle(
                    .linearGradient(
                        colors: [.blue, .purple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .padding(.bottom, 6)
                .scaleEffect(1.05)
                .animation(
                    .easeInOut(duration: 0.9)
                        .repeatForever(autoreverses: true),
                    value: UUID()
                )

            Text("No secure notes yet")
                .font(.headline)
            Text("Tap the + button to create an encrypted note that is protected with Face ID.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button(action: { showAdd() }) {
                Label("Add Secure Note", systemImage: "plus.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
        }
        .padding()
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(store.notesMeta) { meta in
                    NoteCard(meta: meta)
                        .onTapGesture {
                            if BiometricVault.shared.isUnlocked() {
                                showingNote = meta
                            } else {
                                BiometricVault.shared.unlockVault { result in
                                    switch result {
                                    case .success:
                                        unlocked = true
                                        showingNote = meta
                                    case .failure(let err):
                                        statusMessage = err.localizedDescription
                                    }
                                }
                            }
                        }
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Button(action: { showAdd() }) {
                Image(systemName: "plus")
                    .font(.title)
                    .padding()
                    .background(.ultraThinMaterial, in: Circle())
            }
            .padding()
            .shadow(radius: 6)
        }
    }

    private func NoteCard(meta: EncryptedNoteMeta) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(meta.title)
                .font(.headline)
                .lineLimit(1)
            Text(meta.createdAt, style: .date)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial)
        .cornerRadius(12)
        .shadow(radius: 2)
        .padding(.horizontal, 2)
    }

    // MARK: - Actions
    private func onLockUnlock() {
        if BiometricVault.shared.isUnlocked() {
            BiometricVault.shared.lockSession()
            unlocked = false
            statusMessage = "Vault locked"
        } else {
            BiometricVault.shared.unlockVault { result in
                switch result {
                case .success:
                    unlocked = true
                    statusMessage = "Vault unlocked"
                case .failure(let err):
                    statusMessage = err.localizedDescription
                }
            }
        }
    }

    private func showAdd() {
        if !BiometricVault.shared.isUnlocked() {
            BiometricVault.shared.unlockVault { result in
                switch result {
                case .success:
                    unlocked = true
                    showingAdd = true
                case .failure(let err):
                    statusMessage = err.localizedDescription
                }
            }
        } else {
            showingAdd = true
        }
    }
}
