import SwiftUI

@main
struct FutariWalkApp: App {
    @StateObject private var model = AppModel()

    init() {
        JapaneseGlyphFont.applyChrome()
    }

    var body: some Scene {
        WindowGroup {
            LaunchRootView()
                .environmentObject(model)
                .font(DS.FontToken.body)
                .typesettingLanguage(JapaneseGlyphFont.typesettingLanguage)
                .preferredColorScheme(.light)
        }
    }
}
