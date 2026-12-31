import MapKit
import SwiftUI

struct WalkSummaryView: View {
    let summary: WalkSummary
    var onDone: () -> Void

    @EnvironmentObject private var model: AppModel
    @State private var position: MapCameraPosition = .automatic
    @State private var selectedSpotID: UUID?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.lg) {
                    header
                    mapPreview
                    metricsGrid
                    spotSection
                    Button("完了") {
                        onDone()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("button_summary_done")
                }
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.lg)
            }
            .dsScreenCanvas()
            .japaneseNavigationTitle("散歩の記録")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: Binding(
                get: { selectedSpotID != nil },
                set: { if !$0 { selectedSpotID = nil } }
            )) {
                if let selectedSpotID {
                    SpotDetailSheet(spotID: selectedSpotID)
                }
            }
            .onAppear(perform: fitMap)
        }
        .presentationDetents([.large])
        .presentationBackground(DS.ColorToken.canvas)
        .accessibilityIdentifier("sheet_walk_summary")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            Text(summary.route.name)
                .font(DS.FontToken.displayKPI)
                .foregroundStyle(DS.ColorToken.textPrimary)
                .accessibilityIdentifier("label_summary_title")
            Text(WalkRouteFormatting.dateText(summary.route.startedAt))
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)
        }
    }

    private var mapPreview: some View {
        Map(position: $position) {
            if summary.route.points.count >= 2 {
                MapPolyline(coordinates: summary.route.points.map(\.coordinate))
                    .stroke(DS.ColorToken.accent, lineWidth: DS.Stroke.mapRouteStrong)
            }
            if let start = summary.route.points.first {
                Annotation("スタート", coordinate: start.coordinate) {
                    endpointDot(color: DS.ColorToken.sage, label: "S")
                }
            }
            if let goal = summary.route.points.last, summary.route.points.count >= 2 {
                Annotation("ゴール", coordinate: goal.coordinate) {
                    endpointDot(color: DS.ColorToken.accent, label: "G")
                }
            }
            ForEach(summary.spots) { spot in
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
        .frame(height: 220)
        .clipShape(DS.continuousRect(DS.Radius.lg))
        .accessibilityIdentifier("map_summary_route")
    }

    private var metricsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: DS.Space.sm) {
            metric(title: "合計距離", value: WalkRouteFormatting.distanceText(summary.route.distanceKm), id: "label_summary_distance")
            metric(title: "所要時間", value: WalkRouteFormatting.durationText(summary.route.durationSeconds), id: "label_summary_duration")
            metric(title: "平均ペース", value: summary.paceText, id: "label_summary_pace")
            metric(title: "スポット", value: "\(summary.spots.count)", id: "label_summary_spots")
        }
    }

    @ViewBuilder
    private var spotSection: some View {
        if !summary.spots.isEmpty {
            VStack(alignment: .leading, spacing: DS.Space.sm) {
                Text("スポット")
                    .font(DS.FontToken.caption)
                    .foregroundStyle(DS.ColorToken.textTertiary)
                ForEach(summary.spots) { spot in
                    Button {
                        selectedSpotID = spot.id
                    } label: {
                        HStack(spacing: DS.Space.sm) {
                            spotThumb(spot)
                            VStack(alignment: .leading, spacing: DS.Space.xxs) {
                                Text(spot.name)
                                    .font(DS.FontToken.cardTitle)
                                    .foregroundStyle(DS.ColorToken.textPrimary)
                                if spot.hasMemo {
                                    Text(spot.memo)
                                        .font(DS.FontToken.caption)
                                        .foregroundStyle(DS.ColorToken.textSecondary)
                                        .lineLimit(2)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(DS.Space.sm)
                        .background(DS.ColorToken.groupedFill)
                        .clipShape(DS.continuousRect(DS.Radius.md))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("row_summary_spot")
                }
            }
        }
    }

    private func metric(title: String, value: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xxs) {
            Text(title)
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)
            Text(value)
                .font(DS.FontToken.cardTitle)
                .monospacedDigit()
                .foregroundStyle(DS.ColorToken.textPrimary)
                .accessibilityIdentifier(id)
        }
        .padding(DS.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.ColorToken.groupedFill)
        .clipShape(DS.continuousRect(DS.Radius.md))
    }

    @ViewBuilder
    private func spotThumb(_ spot: FavoriteSpot) -> some View {
        if let fileName = spot.photoFileNames.first, model.photoStore.image(named: fileName) != nil || SpotPhotoStore.isRemote(fileName) {
            SpotPhotoView(fileName: fileName, photoStore: model.photoStore)
                .frame(width: 52, height: 52)
                .clipShape(DS.continuousRect(DS.Radius.sm))
        } else {
            ZStack {
                DS.ColorToken.canvas
                Image(systemName: "mappin")
                    .foregroundStyle(DS.ColorToken.accent)
            }
            .frame(width: 52, height: 52)
            .clipShape(DS.continuousRect(DS.Radius.sm))
        }
    }

    private func endpointDot(color: Color, label: String) -> some View {
        Text(label)
            .font(.japanese(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 22, height: 22)
            .background(color)
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.white, lineWidth: 2))
    }

    private func fitMap() {
        let points = summary.route.points
        guard let first = points.first else { return }
        let lats = points.map(\.latitude)
        let lons = points.map(\.longitude)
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
                    latitudeDelta: max(0.008, (maxLat - minLat) * 1.8),
                    longitudeDelta: max(0.008, (maxLon - minLon) * 1.8)
                )
            )
        )
    }
}
