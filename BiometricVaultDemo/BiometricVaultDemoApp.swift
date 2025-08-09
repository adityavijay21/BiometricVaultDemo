import SwiftUI

@main
struct BiometricVaultDemoApp: App {
    @StateObject private var notesStore = NotesStore.shared
    @Environment(\.scenePhase) var scenePhase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(notesStore)
                .onChange(of: scenePhase) { newPhase in
                    if newPhase == .background || newPhase == .inactive {
                        // Lock vault when app backgrounded/inactive
                        BiometricVault.shared.lockSession()
                    }
                }
        }
    }
}
