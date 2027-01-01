import SwiftUI

enum RootTab: Hashable {
    case home
    case walk
    case record
    case profile
}

struct RootTabView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        TabView(selection: $model.selectedTab) {
            HomeView()
                .tabItem { tabLabel("ホーム", systemImage: "figure.2.and.child.holdinghands") }
                .accessibilityIdentifier("tab_home")
                .tag(RootTab.home)

            WalkMapView()
                .tabItem { tabLabel("散歩", systemImage: "map") }
                .accessibilityIdentifier("tab_map")
                .tag(RootTab.walk)

            RecordView()
                .tabItem { tabLabel("記録", systemImage: "scalemass") }
                .accessibilityIdentifier("tab_record")
                .tag(RootTab.record)

            ProfileView()
                .tabItem { tabLabel("プロフィール", systemImage: "person.crop.circle") }
                .accessibilityIdentifier("tab_profile")
                .tag(RootTab.profile)
        }
        .typesettingLanguage(JapaneseGlyphFont.typesettingLanguage)
        .tint(DS.ColorToken.accent)
        .background(DS.ColorToken.canvas)
        .statusToast(enabled: model.selectedTab != .record)
    }

    private func tabLabel(_ title: String, systemImage: String) -> some View {
        Label {
            Text(verbatim: title)
                .font(.japanese(size: 10, weight: .medium))
                .typesettingLanguage(JapaneseGlyphFont.typesettingLanguage)
        } icon: {
            Image(systemName: systemImage)
        }
    }
}
