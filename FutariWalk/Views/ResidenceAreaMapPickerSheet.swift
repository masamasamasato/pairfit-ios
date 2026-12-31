import SwiftUI
import MapKit
import CoreLocation

struct ResidenceAreaMapPickerSheet: View {
    let initialArea: ResidenceArea
    var onSave: (ResidenceArea) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var position: MapCameraPosition
    @State private var draft: ResidenceArea
    @State private var searchText = ""
    @State private var searchResults: [ResidenceSearchResult] = []
    @State private var isResolving = false
    @State private var needsLandPin = false
    @State private var isMapMoving = false
    @State private var resolveTask: Task<Void, Never>?
    @State private var searchTask: Task<Void, Never>?
    @State private var settleTask: Task<Void, Never>?

    init(initialArea: ResidenceArea, onSave: @escaping (ResidenceArea) -> Void) {
        self.initialArea = initialArea.normalized()
        self.onSave = onSave
        let start = Self.startCoordinate(for: initialArea.normalized())
        _position = State(
            initialValue: .region(
                MKCoordinateRegion(
                    center: start,
                    span: MKCoordinateSpan(latitudeDelta: 0.35, longitudeDelta: 0.35)
                )
            )
        )
        _draft = State(initialValue: initialArea.normalized())
    }

    var body: some View {
        NavigationStack {
            ZStack {
                mapLayer
                VStack(spacing: DS.Space.sm) {
                    searchBar
                    if !searchResults.isEmpty {
                        searchResultList
                    }
                    Spacer(minLength: 0)
                    summaryCard
                }
                .padding(.horizontal, DS.Space.screen)
                .padding(.top, DS.Space.xs)
                .padding(.bottom, DS.Space.lg)
            }
            .japaneseNavigationTitle("居住エリア")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(DS.ColorToken.canvas, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                        .accessibilityIdentifier("button_residence_cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(draft.normalized())
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(!draft.hasPrefectureLevel || needsLandPin || draft.normalized() == initialArea.normalized())
                    .accessibilityIdentifier("button_residence_save")
                }
            }
            .onAppear {
                guard Self.shouldResolveOnAppear(initialArea) else { return }
                resolve(coordinate: Self.startCoordinate(for: initialArea.normalized()))
            }
            .onDisappear {
                resolveTask?.cancel()
                searchTask?.cancel()
                settleTask?.cancel()
            }
        }
        .presentationDetents([.large])
        .presentationBackground(DS.ColorToken.canvas)
        .accessibilityIdentifier("sheet_residence_map_picker")
    }

    private var mapLayer: some View {
        Map(position: $position)
            .mapStyle(.standard(elevation: .flat))
            .onMapCameraChange(frequency: .continuous) { _ in
                if !isMapMoving {
                    withAnimation(DS.Motion.spring) {
                        isMapMoving = true
                    }
                }
                settleTask?.cancel()
                settleTask = Task {
                    try? await Task.sleep(nanoseconds: 160_000_000)
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        withAnimation(DS.Motion.spring) {
                            isMapMoving = false
                        }
                    }
                }
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                settleTask?.cancel()
                withAnimation(DS.Motion.spring) {
                    isMapMoving = false
                }
                resolve(coordinate: context.region.center)
            }
            .overlay {
                GeometryReader { geo in
                    ResidenceMapPin(lifted: isMapMoving || isResolving)
                        .position(
                            x: geo.size.width / 2,
                            y: geo.size.height / 2
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .ignoresSafeArea(edges: .bottom)
            .accessibilityIdentifier("residence_map")
    }

    private var searchBar: some View {
        HStack(spacing: DS.Space.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DS.ColorToken.textTertiary)
            TextField("都市・地域・国を検索", text: $searchText)
                .font(DS.FontToken.body)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit { runSearch() }
                .accessibilityIdentifier("field_residence_search")
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    searchResults = []
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(DS.ColorToken.textTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, DS.Space.md)
        .padding(.vertical, DS.Space.sm)
        .dsGlass(material: .ultraThinMaterial, radius: DS.Radius.md)
        .onChange(of: searchText) { _, _ in
            scheduleSearch()
        }
    }

    private var searchResultList: some View {
        VStack(spacing: 0) {
            ForEach(searchResults) { result in
                Button {
                    moveMap(to: result.coordinate)
                    searchResults = []
                    searchText = result.title
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.title)
                            .font(DS.FontToken.cardTitle)
                            .foregroundStyle(DS.ColorToken.textPrimary)
                        if !result.subtitle.isEmpty {
                            Text(result.subtitle)
                                .font(DS.FontToken.caption)
                                .foregroundStyle(DS.ColorToken.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, DS.Space.md)
                    .padding(.vertical, DS.Space.sm)
                }
                .buttonStyle(.plain)
            }
        }
        .dsGlass(material: .ultraThinMaterial, radius: DS.Radius.md)
        .accessibilityIdentifier("list_residence_search")
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.sm) {
            HStack {
                Text(summaryTitle)
                    .font(DS.FontToken.sectionTitle)
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .accessibilityIdentifier("label_residence_draft")
                Spacer()
                if isResolving {
                    ProgressView()
                        .controlSize(.small)
                }
            }
        }
        .padding(DS.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .dsHairlineCard(radius: DS.Radius.lg)
        .accessibilityIdentifier("card_residence_summary")
    }

    private var summaryTitle: String {
        if needsLandPin {
            return "陸地にピンを合わせてください"
        }
        if draft.hasPrefectureLevel {
            return draft.summaryText
        }
        return ProfileIdentity.unsetLabel
    }

    private func scheduleSearch() {
        searchTask?.cancel()
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            searchResults = []
            return
        }
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled else { return }
            await performSearch(query)
        }
    }

    private func runSearch() {
        searchTask?.cancel()
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchTask = Task { await performSearch(query) }
    }

    @MainActor
    private func performSearch(_ query: String) async {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        do {
            let response = try await MKLocalSearch(request: request).start()
            guard !Task.isCancelled else { return }
            searchResults = response.mapItems.prefix(5).compactMap { item in
                guard let coordinate = item.placemark.location?.coordinate else { return nil }
                return ResidenceSearchResult(
                    title: item.name ?? item.placemark.title ?? query,
                    subtitle: item.placemark.title ?? "",
                    coordinate: coordinate
                )
            }
        } catch {
            searchResults = []
        }
    }

    private func moveMap(to coordinate: CLLocationCoordinate2D) {
        position = .region(
            MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.35, longitudeDelta: 0.35)
            )
        )
        resolve(coordinate: coordinate)
    }

    private func resolve(coordinate: CLLocationCoordinate2D) {
        resolveTask?.cancel()
        isResolving = true
        resolveTask = Task {
            let resolved = await Self.resolveArea(
                latitude: coordinate.latitude,
                longitude: coordinate.longitude
            )
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if resolved.hasPrefectureLevel {
                    draft = resolved
                    needsLandPin = false
                } else {
                    needsLandPin = true
                }
                isResolving = false
            }
        }
    }

    static func shouldResolveOnAppear(_ area: ResidenceArea) -> Bool {
        !area.normalized().hasPrefectureLevel
    }

    static func startCoordinate(for area: ResidenceArea) -> CLLocationCoordinate2D {
        let saved = area.normalized()
        if let latitude = saved.latitude, let longitude = saved.longitude {
            return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
        if let code = saved.countryCode,
           let place = ResidenceResolver.fallbackPlaces.first(where: { $0.countryCode == code }) {
            return CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
        }
        return CLLocationCoordinate2D(latitude: 35.6812, longitude: 139.7671)
    }

    private static func resolveArea(
        latitude: Double,
        longitude: Double
    ) async -> ResidenceArea {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        var placemark: ResidencePlacemark?
        do {
            let placemarks = try await CLGeocoder().reverseGeocodeLocation(location)
            if let first = placemarks.first {
                placemark = ResidencePlacemark(
                    latitude: latitude,
                    longitude: longitude,
                    countryCode: first.isoCountryCode,
                    countryName: first.country,
                    administrativeArea: first.administrativeArea,
                    locality: first.locality
                )
            }
        } catch {
            // 圏外や海上では、近い陸地の都道府県・州へ寄せる。
        }
        return ResidenceResolver.resolvedArea(
            placemark: placemark,
            latitude: latitude,
            longitude: longitude
        )
    }
}

private struct ResidenceMapPin: View {
    var lifted: Bool

    private let headDiameter: CGFloat = 38
    private let tipExtension: CGFloat = 20
    private let strokeWidth: CGFloat = 3

    private var shapeHeight: CGFloat { headDiameter + tipExtension }
    private var bodyHeight: CGFloat { shapeHeight + strokeWidth }

    var body: some View {
        ZStack {
            Ellipse()
                .fill(Color(hex: 0x141416).opacity(lifted ? 0.08 : 0.22))
                .frame(width: lifted ? 12 : 18, height: lifted ? 4 : 6)
                .blur(radius: 1.5)
                .offset(y: 3)

            Circle()
                .fill(Color(hex: 0x141416).opacity(0.18))
                .frame(width: 6, height: 6)
                .offset(y: 1)

            pinBody
                .offset(y: -bodyHeight / 2 - (lifted ? 12 : 0))
                .animation(DS.Motion.spring, value: lifted)
        }
        .frame(width: 72, height: 120)
        .accessibilityIdentifier("residence_map_pin")
    }

    private var pinBody: some View {
        ZStack {
            MapPinDropShape()
                .fill(DS.ColorToken.accent)
                .overlay {
                    MapPinDropShape()
                        .stroke(
                            Color.white,
                            style: StrokeStyle(lineWidth: strokeWidth, lineJoin: .round)
                        )
                }
                .frame(width: headDiameter, height: shapeHeight)
                .padding(strokeWidth / 2)
                .compositingGroup()
                .shadow(color: Color(hex: 0x141416).opacity(0.22), radius: 7, y: 3)

            Circle()
                .fill(Color.white)
                .frame(width: 12, height: 12)
                .offset(y: -tipExtension / 2)
        }
        .frame(width: headDiameter + strokeWidth, height: bodyHeight)
    }
}

/// One continuous teardrop outline. The head and tip share a single path, so the white stroke stays on the outside.
private struct MapPinDropShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = rect.width / 2
        let center = CGPoint(x: rect.midX, y: rect.minY + radius)
        let tip = CGPoint(x: rect.midX, y: rect.maxY)
        let drop = tip.y - center.y

        var path = Path()
        guard drop > radius + 0.5 else {
            path.addEllipse(
                in: CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                )
            )
            return path
        }

        let alpha = acos(min(1, radius / drop))
        let left = CGPoint(
            x: center.x - radius * sin(alpha),
            y: center.y + radius * cos(alpha)
        )
        let right = CGPoint(
            x: center.x + radius * sin(alpha),
            y: center.y + radius * cos(alpha)
        )

        path.move(to: tip)
        path.addLine(to: left)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .radians(atan2(left.y - center.y, left.x - center.x)),
            endAngle: .radians(atan2(right.y - center.y, right.x - center.x)),
            clockwise: false
        )
        path.addLine(to: tip)
        path.closeSubpath()
        return path
    }
}

private struct ResidenceSearchResult: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let coordinate: CLLocationCoordinate2D
}
