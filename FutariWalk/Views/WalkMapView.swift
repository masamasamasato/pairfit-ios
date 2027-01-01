import SwiftUI
import MapKit

private enum WalkTabMode: String, CaseIterable, Identifiable {
    case record
    case journey

    var id: String { rawValue }

    var title: String {
        switch self {
        case .record: return "散歩記録"
        case .journey: return "旅チャレンジ"
        }
    }
}

struct WalkMapView: View {
    @EnvironmentObject private var model: AppModel
    @State private var mode: WalkTabMode = .record
    @State private var position: MapCameraPosition = .region(
        MKCoordinateRegion(
            // 下部カードに隠れないよう、初期表示の中心を少し南へ寄せる。
            center: CLLocationCoordinate2D(latitude: 35.678900, longitude: 139.767125),
            span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
        )
    )
    @State private var selectedSpotID: UUID?
    @State private var countdown = WalkStartCountdown()
    @State private var countdownTask: Task<Void, Never>?
    @State private var summary: WalkSummary?

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                Group {
                    if mode == .record {
                        recordMap
                    } else {
                        JourneyView()
                    }
                }
                .ignoresSafeArea(edges: .bottom)

                VStack(spacing: DS.Space.sm) {
                    modePicker
                    if mode == .record {
                        HStack {
                            Spacer()
                            RecenterLocationButton {
                                recenterOnCurrentLocation()
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    if mode == .record {
                        recordSummary
                    }
                }
                .padding(.horizontal, DS.Space.screen)
                .padding(.top, DS.Space.xs)
                .padding(.bottom, DS.Space.xl + DS.Space.xl + DS.Space.xl)

                if countdown.isActive, let remaining = countdown.remaining {
                    countdownOverlay(remaining)
                }
            }
            .background(DS.ColorToken.canvas.ignoresSafeArea())
            .japaneseNavigationTitle("散歩")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(DS.ColorToken.canvas, for: .navigationBar)
            .sheet(isPresented: Binding(
                get: { selectedSpotID != nil },
                set: { if !$0 { selectedSpotID = nil } }
            )) {
                if let selectedSpotID {
                    SpotDetailSheet(spotID: selectedSpotID)
                }
            }
            .sheet(item: $summary) { item in
                WalkSummaryView(summary: item) {
                    summary = nil
                }
            }
            .onAppear {
                model.tracker.requestPermission()
                applyJourneyRequestIfNeeded()
            }
            .onChange(of: model.selectedTab) { _, tab in
                if tab != .walk {
                    model.tracker.stopIdleUpdates()
                } else {
                    model.tracker.requestPermission()
                }
            }
            .onChange(of: model.walkShowsJourney) { _, showJourney in
                if showJourney {
                    applyJourneyRequestIfNeeded()
                }
            }
            .onDisappear {
                cancelCountdown()
                model.tracker.stopIdleUpdates()
            }
            .onReceive(model.tracker.objectWillChange) { _ in
                model.objectWillChange.send()
            }
            .animation(DS.Motion.spring, value: mode)
        }
        .task {
            await model.loadSpots()
        }
        .accessibilityIdentifier("screen_map")
    }

    private var modePicker: some View {
        HStack(spacing: DS.Space.xxs) {
            ForEach(WalkTabMode.allCases) { item in
                let selected = mode == item
                Button {
                    withAnimation(DS.Motion.spring) {
                        mode = item
                    }
                } label: {
                    Text(item.title)
                        .font(DS.FontToken.cardTitle)
                        .foregroundStyle(selected ? Color.white : DS.ColorToken.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Space.xs)
                        .background(selected ? DS.ColorToken.accent : Color.clear)
                        .clipShape(DS.continuousRect(DS.Radius.sm))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
            }
        }
        .padding(DS.Space.xxs)
        .dsGlass(material: .ultraThinMaterial, radius: DS.Radius.md)
        .accessibilityIdentifier("picker_walk_mode")
    }

    private var recordMap: some View {
        Map(position: $position) {
            if model.tracker.livePoints.count >= 2 {
                MapPolyline(coordinates: model.tracker.livePoints.map(\.coordinate))
                    .stroke(DS.ColorToken.accent, lineWidth: DS.Stroke.mapRouteStrong)
            }
            ForEach(model.snapshot.spots) { spot in
                Annotation(spot.name, coordinate: spot.point.coordinate, anchor: .bottom) {
                    Button {
                        selectedSpotID = spot.id
                    } label: {
                        SpotMapPin(spot: spot, photoStore: model.photoStore)
                    }
                    .buttonStyle(.plain)
                }
            }
            Annotation("現在地", coordinate: model.tracker.displayedLocation.coordinate) {
                CurrentLocationMarker()
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .accessibilityIdentifier("walk_map")
    }

    private var recordSummary: some View {
        VStack(alignment: .leading, spacing: DS.Space.sm) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    if model.tracker.isTracking {
                        Text("散歩中")
                            .font(DS.FontToken.sectionTitle)
                            .foregroundStyle(DS.ColorToken.textPrimary)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: DS.Space.xxs) {
                        Text(String(format: "%.2f", model.tracker.liveDistanceKm))
                            .font(DS.FontToken.displayKPI)
                            .monospacedDigit()
                            .foregroundStyle(DS.ColorToken.textPrimary)
                            .accessibilityIdentifier("label_walk_distance")
                        Text("km")
                            .font(DS.FontToken.unit)
                            .foregroundStyle(DS.ColorToken.textSecondary)
                        if model.tracker.isTracking {
                            Text("·")
                                .foregroundStyle(DS.ColorToken.textTertiary)
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                Text(WalkRouteFormatting.elapsedClock(model.tracker.elapsedSeconds(now: context.date)))
                                    .font(DS.FontToken.unit)
                                    .monospacedDigit()
                                    .foregroundStyle(DS.ColorToken.textSecondary)
                                    .accessibilityIdentifier("label_walk_elapsed")
                            }
                        }
                    }
                }
                Spacer()
            }

            Button(model.tracker.isTracking ? "記録を終了" : "散歩を開始") {
                if model.tracker.isTracking {
                    summary = model.finishWalk()
                } else if !countdown.isActive {
                    beginCountdown()
                }
            }
            .buttonStyle(PrimaryButtonStyle(color: model.tracker.isTracking ? DS.ColorToken.accentPressed : DS.ColorToken.accent))
            .disabled(countdown.isActive)
            .accessibilityIdentifier("button_toggle_tracking")

            Button("この地点をピン留め") {
                model.pinSpot(at: currentPinPoint())
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("button_pin_spot")

            NavigationLink {
                WalkHistoryView()
            } label: {
                HStack(spacing: DS.Space.xs) {
                    Text("過去の散歩")
                        .font(DS.FontToken.cardTitle)
                        .foregroundStyle(DS.ColorToken.textPrimary)
                    Spacer()
                    Text("\(model.snapshot.routes.count)件")
                        .font(DS.FontToken.caption)
                        .monospacedDigit()
                        .foregroundStyle(DS.ColorToken.textSecondary)
                    Image(systemName: "chevron.right")
                        .font(.japanese(size: 12, weight: .semibold))
                        .foregroundStyle(DS.ColorToken.textTertiary)
                }
                .padding(.horizontal, DS.Space.sm)
                .padding(.vertical, DS.Space.xs)
                .background(DS.ColorToken.groupedFill)
                .clipShape(DS.continuousRect(DS.Radius.sm))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("row_walk_history_entry")
        }
        .padding(DS.Space.md)
        .dsHairlineCard(radius: DS.Radius.lg)
        .animation(DS.Motion.spring, value: model.tracker.isTracking)
    }

    private func applyJourneyRequestIfNeeded() {
        guard model.walkShowsJourney else { return }
        mode = .journey
        model.walkShowsJourney = false
    }

    private func currentPinPoint() -> GeoPoint {
        model.tracker.displayedLocation
    }

    private func recenterOnCurrentLocation() {
        let location = model.tracker.displayedLocation
        withAnimation(DS.Motion.spring) {
            position = .region(
                MKCoordinateRegion(
                    center: CLLocationCoordinate2D(
                        latitude: location.latitude - 0.0022,
                        longitude: location.longitude
                    ),
                    span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
                )
            )
        }
    }

    private func beginCountdown() {
        if !WalkTrackingService.isSimulator, model.tracker.authorizationDenied {
            model.statusMessage = "位置情報を許可してください"
            return
        }
        countdown.begin()
        countdownTask?.cancel()
        countdownTask = Task { @MainActor in
            while countdown.isActive {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                if countdown.advance() {
                    model.tracker.start()
                }
            }
        }
    }

    private func cancelCountdown() {
        countdownTask?.cancel()
        countdownTask = nil
        countdown.cancel()
    }

    private func countdownOverlay(_ remaining: Int) -> some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
            VStack(spacing: DS.Space.lg) {
                Spacer()
                Text("\(remaining)")
                    .font(.japanese(size: 96, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .monospacedDigit()
                    .accessibilityIdentifier("label_countdown_value")
                    .padding(.horizontal, DS.Space.xl)
                    .padding(.vertical, DS.Space.lg)
                    .dsHairlineCard(radius: DS.Radius.lg)
                Spacer()
                Button("キャンセル") {
                    cancelCountdown()
                }
                .font(DS.FontToken.cardTitle)
                .foregroundStyle(DS.ColorToken.textPrimary)
                .padding(.horizontal, DS.Space.lg)
                .padding(.vertical, DS.Space.sm)
                .background(Color.white)
                .clipShape(Capsule())
                .accessibilityIdentifier("button_countdown_cancel")
                .padding(.bottom, DS.Space.xl + DS.Space.xl)
            }
        }
        .accessibilityIdentifier("overlay_walk_countdown")
    }
}
