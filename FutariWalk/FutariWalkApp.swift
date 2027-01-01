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
                .environment(\.locale, Locale(identifier: JapaneseGlyphFont.localeIdentifier))
                .font(Font(JapaneseGlyphFont.scaledUIFont(textStyle: .body)))
                .typesettingLanguage(JapaneseGlyphFont.typesettingLanguage)
                .preferredColorScheme(.light)
        }
    }
}
