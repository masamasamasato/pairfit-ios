import MapKit
import SwiftUI

struct HomeJourneyMiniMap: View {
    var course: JourneyCourse
    var myDistanceKm: Double
    var partnerDistanceKm: Double
    var myName: String
    var partnerName: String
    var myColor: Color = DS.ColorToken.homeTerracotta
    var partnerColor: Color = DS.ColorToken.homeSage
    var showsPartner: Bool = true

    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        let coordinates = HomeDashboardMetrics.pairCoordinates(
            course: course,
            myDistanceKm: myDistanceKm,
            partnerDistanceKm: partnerDistanceKm
        )
        let split = course.splitRoute(at: myDistanceKm)
        let remainingSegments = JourneyCourse.polylineSegments(split.remaining)
        let reachedSegments = JourneyCourse.polylineSegments(split.reached)

        Map(position: $position, interactionModes: []) {
            ForEach(Array(remainingSegments.enumerated()), id: \.offset) { _, segment in
                MapPolyline(coordinates: segment)
                    .stroke(
                        DS.ColorToken.journeyRemaining,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                    )
            }
            ForEach(Array(reachedSegments.enumerated()), id: \.offset) { _, segment in
                MapPolyline(coordinates: segment)
                    .stroke(
                        myColor,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                    )
            }
            Annotation("", coordinate: coordinates.mine.coordinate, anchor: .leading) {
                previewMarker(
                    title: myName,
                    tint: myColor,
                    id: "marker_home_journey_me",
                    labelOnTrailing: true
                )
            }
            if showsPartner {
                Annotation("", coordinate: coordinates.partner.coordinate, anchor: .bottom) {
                    previewMarker(
                        title: partnerName,
                        tint: partnerColor,
                        id: "marker_home_journey_partner",
                        labelOnTrailing: true,
                        labelAbove: true
                    )
                }
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .mapControlVisibility(.hidden)
        .frame(height: HomeJourneyPreviewLayout.mapHeight)
        .clipShape(RoundedRectangle(cornerRadius: HomeJourneyPreviewLayout.mapCornerRadius, style: .continuous))
        .allowsHitTesting(false)
        .accessibilityIdentifier("map_home_journey_preview")
        .accessibilityLabel("旅チャレンジのミニマップ")
        .onAppear { fitMap() }
        .onChange(of: myDistanceKm) { _, _ in fitMap() }
        .onChange(of: partnerDistanceKm) { _, _ in fitMap() }
        .onChange(of: course.id) { _, _ in fitMap() }
    }

    private func previewMarker(
        title: String,
        tint: Color,
        id: String,
        labelOnTrailing: Bool,
        labelAbove: Bool = false
    ) -> some View {
        Group {
            if labelAbove {
                VStack(spacing: 2) {
                    markerLabel(title)
                    pin(tint)
                }
            } else {
                HStack(spacing: 4) {
                    if !labelOnTrailing {
                        markerLabel(title)
                    }
                    pin(tint)
                    if labelOnTrailing {
                        markerLabel(title)
                    }
                }
            }
        }
        .accessibilityIdentifier(id)
        .accessibilityLabel(title)
    }

    private func pin(_ tint: Color) -> some View {
        Circle()
            .fill(tint)
            .frame(width: 12, height: 12)
            .overlay(Circle().stroke(Color.white, lineWidth: 2))
    }

    private func markerLabel(_ title: String) -> some View {
        Text(title)
            .font(.japanese(size: 11, weight: .semibold))
            .foregroundStyle(DS.ColorToken.homeInk)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: 72, alignment: .leading)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.white)
            .clipShape(Capsule())
    }

    private func fitMap() {
        position = .region(
            course.homePreviewMapRegion(
                myDistanceKm: myDistanceKm,
                partnerDistanceKm: partnerDistanceKm
            )
        )
    }
}
