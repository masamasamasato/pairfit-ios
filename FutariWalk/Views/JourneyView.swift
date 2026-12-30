import MapKit
import SwiftUI

struct JourneyView: View {
    @EnvironmentObject private var model: AppModel
    @State private var position: MapCameraPosition = .automatic

    private var course: JourneyCourse {
        JourneyCatalog.course(model.snapshot.journey.selectedCourseID)
    }

    private var distanceKm: Double {
        model.snapshot.journey.distance(for: course.id)
    }

    private var partnerDistanceKm: Double {
        model.snapshot.partner.journeyDistance(for: course.id)
    }

    private var pairJourney: PairJourneySnapshot {
        HomeDashboardMetrics.pairJourney(
            course: course,
            myDistanceKm: distanceKm,
            partnerDistanceKm: partnerDistanceKm
        )
    }

    private var myDisplayName: String {
        ProfileIdentity.preferredSelfDisplayName(
            profileName: model.snapshot.profile.displayName,
            summaryName: model.homeScreen?.myName
        )
    }

    private var partnerDisplayName: String {
        model.snapshot.partner.resolvedDisplayName
    }

    private var myColor: Color {
        model.snapshot.profile.imageColor.color
    }

    private var partnerColor: Color {
        model.snapshot.partner.imageColor.color
    }

    var body: some View {
        ZStack(alignment: .top) {
            journeyMap
                .ignoresSafeArea(edges: .bottom)

            VStack(spacing: DS.Space.sm) {
                Color.clear.frame(height: DS.Space.xl + DS.Space.sm)
                coursePills
                Spacer(minLength: 0)
                summaryCard
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.top, DS.Space.xs)
            .padding(.bottom, DS.Space.xl + DS.Space.xl + DS.Space.xl)
        }
        .onAppear { fitMap() }
        .task {
            await model.loadTravel()
            fitMap()
        }
        .onChange(of: course.id) { _, _ in
            withAnimation(DS.Motion.spring) {
                fitMap()
            }
        }
        .onChange(of: distanceKm) { _, _ in
            fitMap()
        }
        .onChange(of: partnerDistanceKm) { _, _ in
            fitMap()
        }
        .accessibilityIdentifier("screen_journey")
    }

    private var coursePills: some View {
        HStack(spacing: DS.Space.xs) {
            ForEach(JourneyCourseID.allCases) { id in
                let selected = id == course.id
                let active = model.snapshot.journey.isActive(id)
                Button {
                    guard !selected else { return }
                    withAnimation(DS.Motion.spring) {
                        model.selectJourneyCourse(id)
                    }
                } label: {
                    Text(id.title)
                        .font(DS.FontToken.caption)
                        .foregroundStyle(selected ? Color.white : DS.ColorToken.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Space.xs)
                        .background(selected ? DS.ColorToken.accent : (active ? DS.ColorToken.accentTint : Color.clear))
                        .clipShape(DS.continuousRect(DS.Radius.sm))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("button_journey_challenge_\(id.rawValue)")
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityLabel(active ? "\(id.title)、挑戦中" : "\(id.title)、挑戦する")
            }
        }
        .padding(DS.Space.xxs)
        .dsGlass(material: .ultraThinMaterial, radius: DS.Radius.md)
        .accessibilityIdentifier("picker_journey_course")
        .animation(DS.Motion.spring, value: course.id)
    }

    private var journeyMap: some View {
        let split = course.splitRoute(at: distanceKm)
        let coordinates = HomeDashboardMetrics.pairCoordinates(
            course: course,
            myDistanceKm: distanceKm,
            partnerDistanceKm: partnerDistanceKm
        )
        let remainingSegments = JourneyCourse.polylineSegments(split.remaining)
        let reachedSegments = JourneyCourse.polylineSegments(split.reached)
        return Map(position: $position) {
            ForEach(Array(remainingSegments.enumerated()), id: \.offset) { _, segment in
                MapPolyline(coordinates: segment)
                    .stroke(DS.ColorToken.journeyRemaining, style: StrokeStyle(lineWidth: DS.Stroke.mapRouteStrong, lineCap: .round, lineJoin: .round))
            }
            ForEach(Array(reachedSegments.enumerated()), id: \.offset) { _, segment in
                MapPolyline(coordinates: segment)
                    .stroke(myColor, style: StrokeStyle(lineWidth: DS.Stroke.mapRouteStrong, lineCap: .round, lineJoin: .round))
            }
            ForEach(course.checkpoints) { checkpoint in
                let reached = distanceKm + 1e-9 >= checkpoint.distanceKm
                    || partnerDistanceKm + 1e-9 >= checkpoint.distanceKm
                Marker(checkpoint.name, coordinate: checkpoint.point.coordinate)
                    .tint(reached ? DS.ColorToken.terracotta : DS.ColorToken.textTertiary)
            }
            Annotation("", coordinate: coordinates.mine.coordinate, anchor: .bottom) {
                pairMarker(title: myDisplayName, tint: myColor, id: "marker_journey_me")
            }
            Annotation("", coordinate: coordinates.partner.coordinate, anchor: .bottom) {
                pairMarker(title: partnerDisplayName, tint: partnerColor, id: "marker_journey_partner")
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .mapControlVisibility(.hidden)
        .accessibilityIdentifier("journey_map")
    }

    private func pairMarker(title: String, tint: Color, id: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 88)
                .padding(.horizontal, DS.Space.xs)
                .padding(.vertical, 2)
                .background(Color.white)
                .clipShape(Capsule())
                .shadow(color: Color(hex: 0x141416).opacity(0.12), radius: 3, y: 1)
            Circle()
                .fill(tint)
                .frame(width: 16, height: 16)
                .overlay(Circle().stroke(Color.white, lineWidth: 3))
                .shadow(color: Color(hex: 0x141416).opacity(0.16), radius: 3, y: 1)
        }
        .accessibilityIdentifier(id)
        .accessibilityLabel(title)
    }

    private var summaryCard: some View {
        let next = course.nextCheckpoint(distanceKm: distanceKm)
        let progress = course.progressRatio(distanceKm: distanceKm)
        return VStack(alignment: .leading, spacing: DS.Space.sm) {
            Text(course.title)
                .font(DS.FontToken.sectionTitle)
                .foregroundStyle(DS.ColorToken.textPrimary)

            DSProgressBar(progress: progress, tint: myColor)
                .accessibilityIdentifier("label_journey_progress")

            HStack(alignment: .top, spacing: DS.Space.sm) {
                summaryStat(
                    title: myDisplayName,
                    value: String(format: "%.1f", distanceKm),
                    unit: "km",
                    id: "label_journey_distance",
                    tint: myColor
                )
                summaryStat(
                    title: partnerDisplayName,
                    value: String(format: "%.1f", partnerDistanceKm),
                    unit: "km",
                    id: "label_journey_partner_distance",
                    tint: partnerColor
                )
                summaryStat(
                    title: pairJourney.partnerGapTitle(partnerName: partnerDisplayName),
                    titleName: pairJourney.partnerGapTitleParts(partnerName: partnerDisplayName).name,
                    titleSuffix: pairJourney.partnerGapTitleParts(partnerName: partnerDisplayName).suffix,
                    value: String(format: "%.1f", pairJourney.gapKm),
                    unit: "km",
                    id: "label_journey_gap"
                )
            }

            HStack {
                Text(next?.name ?? "ゴール")
                    .font(DS.FontToken.cardTitle)
                    .foregroundStyle(DS.ColorToken.textPrimary)
                Spacer()
                Text(String(format: "%.1f km", course.remainingToNextKm(distanceKm: distanceKm)))
                    .font(DS.FontToken.caption)
                    .monospacedDigit()
                    .foregroundStyle(DS.ColorToken.textSecondary)
                    .accessibilityIdentifier("label_journey_remaining")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.Space.xs) {
                    ForEach(course.checkpoints) { checkpoint in
                        let reached = distanceKm + 1e-9 >= checkpoint.distanceKm
                        HStack(spacing: DS.Space.xxs) {
                            Image(systemName: reached ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(reached ? myColor : DS.ColorToken.textTertiary)
                            Text(checkpoint.name)
                                .font(DS.FontToken.caption)
                                .foregroundStyle(DS.ColorToken.textPrimary)
                        }
                        .padding(.horizontal, DS.Space.xs)
                        .padding(.vertical, DS.Space.xs)
                        .background(reached ? myColor.opacity(0.10) : DS.ColorToken.groupedFill)
                        .clipShape(DS.continuousRect(DS.Radius.sm))
                    }
                }
            }
            .accessibilityIdentifier("list_journey_checkpoints")
        }
        .padding(DS.Space.md)
        .dsHairlineCard(radius: DS.Radius.lg)
        .animation(DS.Motion.spring, value: distanceKm)
        .animation(DS.Motion.spring, value: course.id)
    }

    private func summaryStat(
        title: String,
        titleName: String? = nil,
        titleSuffix: String? = nil,
        value: String,
        unit: String,
        id: String,
        tint: Color = DS.ColorToken.textPrimary
    ) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xxs) {
            if let titleName, let titleSuffix {
                NamePreservingPhrase(
                    name: titleName,
                    suffix: titleSuffix,
                    font: DS.FontToken.caption,
                    tint: DS.ColorToken.textTertiary
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(title)
                    .font(DS.FontToken.caption)
                    .foregroundStyle(DS.ColorToken.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            DSKPIValue(value: value, unit: unit, font: DS.FontToken.sectionTitle, tint: tint)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func fitMap() {
        position = .region(
            course.pairMapRegion(
                myDistanceKm: distanceKm,
                partnerDistanceKm: partnerDistanceKm
            )
        )
    }
}
