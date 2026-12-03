import SwiftUI

@main
struct CollieApp: App {
    @StateObject private var shell = ShellModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(shell)
        }
    }
}
