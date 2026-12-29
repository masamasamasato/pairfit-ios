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
                .tabItem { Label("ホーム", systemImage: "figure.2.and.child.holdinghands") }
                .accessibilityIdentifier("tab_home")
                .tag(RootTab.home)

            WalkMapView()
                .tabItem { Label("散歩", systemImage: "map") }
                .accessibilityIdentifier("tab_map")
                .tag(RootTab.walk)

            RecordView()
                .tabItem { Label("記録", systemImage: "scalemass") }
                .accessibilityIdentifier("tab_record")
                .tag(RootTab.record)

            ProfileView()
                .tabItem { Label("プロフィール", systemImage: "person.crop.circle") }
                .accessibilityIdentifier("tab_profile")
                .tag(RootTab.profile)
        }
        .tint(DS.ColorToken.accent)
        .background(DS.ColorToken.canvas)
        .statusToast(enabled: model.selectedTab != .record)
    }
}
