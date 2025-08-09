import SwiftUI

struct ContentView: View {
    @State private var status = "Vault not initialized"
    @State private var decryptedMessage = ""

    var body: some View {
        VStack(spacing: 20) {
            Text(status).font(.headline)

            Button("Setup Vault") {
                BiometricVault.shared.setupVault { result in
                    DispatchQueue.main.async {
                        switch result {
                        case .success:
                            status = "Vault initialized"
                        case .failure(let error):
                            status = "Error: \(error.localizedDescription)"
                        }
                    }
                }
            }

            Button("Encrypt 'Hello'") {
                do {
                    let encrypted = try BiometricVault.shared.encrypt(
                        plaintext: "Hello".data(using: .utf8)!
                    )
                    UserDefaults.standard.set(encrypted, forKey: "vault_data")
                    status = "Encrypted and saved"
                } catch {
                    status = "Error: \(error.localizedDescription)"
                }
            }

            Button("Decrypt") {
                do {
                    if let encrypted = UserDefaults.standard.data(forKey: "vault_data") {
                        let decrypted = try BiometricVault.shared.decrypt(ciphertextCombined: encrypted)
                        decryptedMessage = String(data: decrypted, encoding: .utf8) ?? ""
                        status = "Decrypted: \(decryptedMessage)"
                    } else {
                        status = "No data found"
                    }
                } catch {
                    status = "Error: \(error.localizedDescription)"
                }
            }
        }
        .padding()
    }
}
