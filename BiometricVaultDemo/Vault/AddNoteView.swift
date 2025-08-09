import SwiftUI

/// AddNoteView
/// - onSave: closure called with (title, body) when user taps Save
struct AddNoteView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title: String = ""
    @State private var bodyText: String = ""
    @State private var isSaving = false
    @State private var showValidationError = false

    // closure-shaped initializer to match HomeView usage
    var onSave: (String, String) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                TextField("Title", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .autocapitalization(.words)
                    .padding(.top, 6)

                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                    TextEditor(text: $bodyText)
                        .padding(8)
                        .frame(minHeight: 180)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("New Secure Note")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) {
                        if isSaving {
                            ProgressView()
                        } else {
                            Text("Save")
                        }
                    }
                    .disabled(isSaving || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("Validation", isPresented: $showValidationError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Please enter both a title and content.")
            }
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: title)
    }

    private func save() {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let b = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty && !b.isEmpty else {
            showValidationError = true
            return
        }

        isSaving = true
        // call the onSave closure on a background queue so heavy IO won't block UI
        Task.detached(priority: .userInitiated) {
            onSave(t, b)
            await MainActor.run {
                isSaving = false
                dismiss()
            }
        }
    }
}
