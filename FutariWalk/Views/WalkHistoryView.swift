import MapKit
import SwiftUI

struct WalkHistoryView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            if model.snapshot.routes.isEmpty {
                Text("まだ散歩の記録はありません")
                    .font(DS.FontToken.body)
                    .foregroundStyle(DS.ColorToken.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(model.snapshot.routes) { route in
                        NavigationLink {
                            WalkRouteDetailView(routeID: route.id)
                        } label: {
                            WalkHistoryRow(
                                route: route,
                                spotCount: model.spots(for: route).count,
                                thumbnail: thumbnail(for: route)
                            )
                        }
                        .listRowInsets(EdgeInsets(top: 6, leading: DS.Space.screen, bottom: 6, trailing: DS.Space.screen))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button("削除", role: .destructive) {
                                model.deleteRoute(id: route.id)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(DS.ColorToken.canvas.ignoresSafeArea())
        .navigationTitle("過去の散歩")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(DS.ColorToken.canvas, for: .navigationBar)
        .task {
            await model.loadWalks()
        }
        .accessibilityIdentifier("screen_walk_history")
    }

    private func thumbnail(for route: WalkRoute) -> UIImage? {
        guard let fileName = model.thumbnailFileName(for: route) else { return nil }
        return model.photoStore.image(named: fileName)
    }
}

private struct WalkHistoryRow: View {
    let route: WalkRoute
    let spotCount: Int
    let thumbnail: UIImage?

    var body: some View {
        HStack(spacing: DS.Space.sm) {
            thumbnailView
            VStack(alignment: .leading, spacing: DS.Space.xxs) {
                Text(WalkRouteFormatting.dateText(route.startedAt))
                    .font(DS.FontToken.caption)
                    .foregroundStyle(DS.ColorToken.textTertiary)
                Text(route.name)
                    .font(DS.FontToken.cardTitle)
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .lineLimit(1)
                HStack(spacing: DS.Space.xs) {
                    Text(WalkRouteFormatting.distanceText(route.distanceKm))
                    Text(WalkRouteFormatting.durationText(route.durationSeconds))
                    if spotCount > 0 {
                        Text("スポット \(spotCount)")
                    }
                }
                .font(DS.FontToken.caption)
                .monospacedDigit()
                .foregroundStyle(DS.ColorToken.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(DS.Space.sm)
        .background(DS.ColorToken.groupedFill)
        .clipShape(DS.continuousRect(DS.Radius.md))
        .accessibilityIdentifier("row_walk_history")
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let thumbnail {
            Image(uiImage: thumbnail)
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(DS.continuousRect(DS.Radius.sm))
        } else {
            ZStack {
                DS.ColorToken.canvas
                Image(systemName: "figure.walk")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(DS.ColorToken.accent)
            }
            .frame(width: 56, height: 56)
            .clipShape(DS.continuousRect(DS.Radius.sm))
        }
    }
}

struct WalkRouteDetailView: View {
    let routeID: UUID

    @EnvironmentObject private var model: AppModel
    @State private var selectedSpotID: UUID?
    @State private var position: MapCameraPosition = .automatic

    private var route: WalkRoute? {
        model.snapshot.routes.first { $0.id == routeID }
    }

    var body: some View {
        Group {
            if let route {
                ScrollView {
                    VStack(alignment: .leading, spacing: DS.Space.lg) {
                        mapCard(route)
                        stats(route)
                        spotSection(route)
                    }
                    .padding(.horizontal, DS.Space.screen)
                    .padding(.vertical, DS.Space.lg)
                }
            } else {
                Text("この散歩は削除されています")
                    .font(DS.FontToken.body)
                    .foregroundStyle(DS.ColorToken.textSecondary)
            }
        }
        .dsScreenCanvas()
        .navigationTitle(route?.name ?? "散歩")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: Binding(
            get: { selectedSpotID != nil },
            set: { if !$0 { selectedSpotID = nil } }
        )) {
            if let selectedSpotID {
                SpotDetailSheet(spotID: selectedSpotID)
            }
        }
        .onAppear { fitMap() }
        .task {
            await model.loadWalk(id: routeID)
            fitMap()
        }
        .accessibilityIdentifier("screen_walk_route_detail")
    }

    private func mapCard(_ route: WalkRoute) -> some View {
        Map(position: $position) {
            if route.points.count >= 2 {
                MapPolyline(coordinates: route.points.map(\.coordinate))
                    .stroke(DS.ColorToken.accent, lineWidth: DS.Stroke.mapRouteStrong)
            }
            ForEach(model.spots(for: route)) { spot in
                Annotation(spot.name, coordinate: spot.point.coordinate, anchor: .bottom) {
                    Button {
                        selectedSpotID = spot.id
                    } label: {
                        SpotMapPin(spot: spot, photoStore: model.photoStore)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .frame(height: 240)
        .clipShape(DS.continuousRect(DS.Radius.lg))
    }

    private func stats(_ route: WalkRoute) -> some View {
        HStack {
            stat(title: "距離", value: WalkRouteFormatting.distanceText(route.distanceKm))
            Spacer()
            stat(title: "時間", value: WalkRouteFormatting.durationText(route.durationSeconds))
            Spacer()
            stat(title: "日付", value: WalkRouteFormatting.dateText(route.startedAt))
        }
        .padding(DS.Space.md)
        .background(DS.ColorToken.groupedFill)
        .clipShape(DS.continuousRect(DS.Radius.md))
    }

    private func stat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xxs) {
            Text(title)
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)
            Text(value)
                .font(DS.FontToken.cardTitle)
                .monospacedDigit()
                .foregroundStyle(DS.ColorToken.textPrimary)
        }
    }

    @ViewBuilder
    private func spotSection(_ route: WalkRoute) -> some View {
        let spots = model.spots(for: route)
        if !spots.isEmpty {
            VStack(alignment: .leading, spacing: DS.Space.sm) {
                Text("スポット")
                    .font(DS.FontToken.caption)
                    .foregroundStyle(DS.ColorToken.textTertiary)
                ForEach(spots) { spot in
                    Button {
                        selectedSpotID = spot.id
                    } label: {
                        HStack {
                            Text(spot.name)
                                .font(DS.FontToken.cardTitle)
                                .foregroundStyle(DS.ColorToken.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(DS.ColorToken.textTertiary)
                        }
                        .padding(DS.Space.md)
                        .background(DS.ColorToken.groupedFill)
                        .clipShape(DS.continuousRect(DS.Radius.md))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func fitMap() {
        guard let route, let first = route.points.first else { return }
        let lats = route.points.map(\.latitude)
        let lons = route.points.map(\.longitude)
        let minLat = lats.min() ?? first.latitude
        let maxLat = lats.max() ?? first.latitude
        let minLon = lons.min() ?? first.longitude
        let maxLon = lons.max() ?? first.longitude
        position = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: (minLat + maxLat) / 2,
                    longitude: (minLon + maxLon) / 2
                ),
                span: MKCoordinateSpan(
                    latitudeDelta: max(0.008, (maxLat - minLat) * 1.6),
                    longitudeDelta: max(0.008, (maxLon - minLon) * 1.6)
                )
            )
        )
    }
}
