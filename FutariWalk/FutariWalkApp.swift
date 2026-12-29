import SwiftUI

@main
struct FutariWalkApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            LaunchRootView()
                .environmentObject(model)
                .preferredColorScheme(.light)
        }
    }
}
