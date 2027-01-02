import SwiftUI
import UIKit

@MainActor
final class PairFitAppDelegate: NSObject, UIApplicationDelegate {
    let model = AppModel()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        model.startHealthObserverForLaunch()
        Task { @MainActor in
            await model.prepareHealthBackgroundDeliveryForLaunch()
        }
        return true
    }
}

@main
struct PairFitApp: App {
    @UIApplicationDelegateAdaptor(PairFitAppDelegate.self) private var appDelegate

    init() {
        JapaneseGlyphFont.applyChrome()
    }

    var body: some Scene {
        WindowGroup {
            LaunchRootView()
                .environmentObject(appDelegate.model)
                .environment(\.locale, Locale(identifier: JapaneseGlyphFont.localeIdentifier))
                .font(Font(JapaneseGlyphFont.scaledUIFont(textStyle: .body)))
                .typesettingLanguage(JapaneseGlyphFont.typesettingLanguage)
                .preferredColorScheme(.light)
        }
    }
}
