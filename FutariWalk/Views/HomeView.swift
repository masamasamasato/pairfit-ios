import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: AppModel
    @State private var battleMode: HomeBattleMode = .weight
    @State private var battlePeriod: HomeBattlePeriod = .week

    private var myAvatarStage: AvatarStage {
        if let stage = model.homeScreen?.myStage, let mapped = AvatarStage(rawValue: stage) {
            return mapped
        }
        return AvatarStage.stage(forBMI: model.snapshot.profile.bmi)
    }

    private var partnerAvatarGender: Gender {
        if let home = model.homeScreen {
            let stored = home.partnerGender.avatarGender
            let mine = home.myGender.avatarGender
            if stored != mine { return stored }
            return mine == .female ? .male : .female
        }
        let stored = model.snapshot.partner.gender.avatarGender
        let mine = model.snapshot.profile.gender.avatarGender
        if stored != mine {
            return stored
        }
        return mine == .female ? .male : .female
    }

    private var myAvatarGender: Gender {
        model.homeScreen?.myGender ?? model.snapshot.profile.gender
    }

    private var partnerAvatarStage: AvatarStage {
        if let stage = model.homeScreen?.partnerStage, let mapped = AvatarStage(rawValue: stage) {
            return mapped
        }
        return AvatarStage.stage(forBMI: model.snapshot.partner.bmi)
    }

    private var periodChange: WeeklyWeightComparison {
        if let home = model.homeScreen {
            return home.weightChange
        }
        return HomeDashboardMetrics.comparison(
            period: battlePeriod,
            myCurrentKg: model.snapshot.profile.weightKg,
            myLogs: model.snapshot.weightLogs,
            partnerCurrentKg: model.snapshot.partner.currentWeightKg,
            partnerLogs: model.snapshot.partner.weightLogs,
            myPrivacy: model.snapshot.profile.privacyLevel,
            partnerPrivacy: model.snapshot.partner.privacyLevel,
            myStartKg: model.snapshot.profile.monthStartWeightKg,
            partnerStartKg: model.snapshot.partner.monthStartWeightKg
        )
    }

    private var myDistanceKm: Double {
        if let home = model.homeScreen {
            return home.myDistanceKm
        }
        return HomeDashboardMetrics.distanceKm(
            period: battlePeriod,
            weeklyKm: model.snapshot.myWeeklyDistanceKm,
            monthlyKm: model.snapshot.myMonthlyDistanceKm,
            lifetimeKm: model.snapshot.myLifetimeDistanceKm,
            routes: model.snapshot.routes
        )
    }

    private var partnerDistanceKm: Double {
        if let home = model.homeScreen {
            return home.partnerDistanceKm
        }
        return HomeDashboardMetrics.distanceKm(
            period: battlePeriod,
            weeklyKm: model.snapshot.partner.weeklyDistanceKm,
            monthlyKm: model.snapshot.partner.monthlyDistanceKm,
            lifetimeKm: model.snapshot.partner.lifetimeDistanceKm,
            routes: []
        )
    }

    private var showsPartner: Bool {
        model.homeScreen?.hasPartner ?? true
    }

    private var showsJourneyCard: Bool {
        Self.showsJourneyCard(homeScreen: model.homeScreen)
    }

    static func showsJourneyCard(homeScreen: HomeScreenData?) -> Bool {
        guard let homeScreen else { return true }
        return homeScreen.journeyCourseID != nil
    }

    private var pairJourney: PairJourneySnapshot {
        if let home = model.homeScreen,
           let raw = home.journeyCourseID,
           let courseID = JourneyCourseID(rawValue: raw) {
            return HomeDashboardMetrics.pairJourney(
                course: JourneyCatalog.course(courseID),
                myDistanceKm: home.journeyMyKm ?? 0,
                partnerDistanceKm: showsPartner ? (home.journeyPartnerKm ?? 0) : 0
            )
        }
        return HomeDashboardMetrics.pairJourney(snapshot: model.snapshot)
    }

    private var activeJourneyCourse: JourneyCourse {
        if let raw = model.homeScreen?.journeyCourseID, let courseID = JourneyCourseID(rawValue: raw) {
            return JourneyCatalog.course(courseID)
        }
        return JourneyCatalog.course(model.snapshot.journey.selectedCourseID)
    }

    private var myColor: Color {
        model.homeScreen?.myColor ?? model.snapshot.profile.imageColor.color
    }

    private var partnerColor: Color {
        model.homeScreen?.partnerColor ?? model.snapshot.partner.imageColor.color
    }

    private var myDisplayName: String {
        ProfileIdentity.preferredSelfDisplayName(
            profileName: model.snapshot.profile.displayName,
            summaryName: model.homeScreen?.myName
        )
    }

    private var partnerDisplayName: String {
        ProfileIdentity.resolvedPartnerName(model.homeScreen?.partnerName ?? model.snapshot.partner.displayName)
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let avatarSide = HomePairLayout.avatarSide(availableWidth: geo.size.width)
                let scrollViewport = geo.frame(in: .global)
                ScrollView {
                    VStack(alignment: .leading, spacing: DS.Space.sm) {
                        pairAvatars(side: avatarSide, viewport: scrollViewport)
                        battleFocusCard
                        if showsJourneyCard {
                            journeyPairSection
                        }
                    }
                    .padding(.horizontal, DS.Space.screen)
                    .padding(.top, DS.Space.xxs)
                    .padding(.bottom, HomeJourneyPreviewLayout.scrollBottomInset)
                }
                .background(DS.ColorToken.canvas)
                .accessibilityIdentifier("scroll_home")
            }
            .background(DS.ColorToken.canvas)
            .navigationTitle(AppIdentity.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(DS.ColorToken.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .background(DS.ColorToken.canvas.ignoresSafeArea())
        .accessibilityIdentifier("screen_home")
        .task {
            await model.loadHomeSummary(period: battlePeriod)
        }
        .onChange(of: battlePeriod) { _, period in
            Task { await model.loadHomeSummary(period: period) }
        }
    }

    private func pairAvatars(side: CGFloat, viewport: CGRect) -> some View {
        HStack(alignment: .bottom, spacing: HomePairLayout.pairSpacing) {
            avatarColumn(
                gender: myAvatarGender,
                stage: myAvatarStage,
                name: myDisplayName,
                color: myColor,
                side: side,
                viewport: viewport,
                avatarID: "home_avatar_me",
                stageID: "label_home_stage_me",
                colorID: "dot_home_color_me"
            )
            if showsPartner {
                avatarColumn(
                    gender: partnerAvatarGender,
                    stage: partnerAvatarStage,
                    name: partnerDisplayName,
                    color: partnerColor,
                    side: side,
                    viewport: viewport,
                    avatarID: "home_avatar_partner",
                    stageID: "label_home_stage_partner",
                    colorID: "dot_home_color_partner"
                )
            }
        }
        .padding(.horizontal, HomePairLayout.horizontalInset - DS.Space.screen)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("home_pair_avatars")
    }

    private func avatarColumn(
        gender: Gender,
        stage: AvatarStage,
        name: String,
        color: Color,
        side: CGFloat,
        viewport: CGRect,
        avatarID: String,
        stageID: String,
        colorID: String
    ) -> some View {
        VStack(spacing: DS.Space.xxs) {
            homeAvatarFigure(gender: gender, stage: stage, columnWidth: side, viewport: viewport)
                .accessibilityIdentifier(avatarID)
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                    .accessibilityIdentifier(colorID)
                Text(name)
                    .font(DS.FontToken.cardTitle)
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Text(stage.pairStageLabel)
                .font(DS.FontToken.caption)
                .monospacedDigit()
                .foregroundStyle(DS.ColorToken.textSecondary)
                .padding(.horizontal, DS.Space.xs)
                .padding(.vertical, 2)
                .background(DS.ColorToken.surface)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(DS.ColorToken.hairlineBorder, lineWidth: DS.Stroke.card)
                )
                .accessibilityIdentifier(stageID)
                .accessibilityLabel("\(name)、\(stage.pairStageLabel)")
        }
        .frame(maxWidth: .infinity)
    }

    private func homeAvatarFigure(
        gender: Gender,
        stage: AvatarStage,
        columnWidth: CGFloat,
        viewport: CGRect
    ) -> some View {
        HomeAvatarFigure(
            gender: gender,
            stage: stage,
            columnWidth: columnWidth,
            viewport: viewport
        )
    }

    private var battleFocusCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.md) {
            HStack(alignment: .center, spacing: DS.Space.sm) {
                battleSegment
                    .layoutPriority(1)
                Spacer(minLength: DS.Space.xs)
                if showsPartner {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(leadTint)
                            .frame(width: 7, height: 7)
                        NamePreservingPhrase(
                            name: leadParts.name,
                            suffix: leadParts.suffix,
                            font: DS.FontToken.caption,
                            tint: DS.ColorToken.homeInk,
                            identifier: battleMode == .weight ? "badge_home_weight_lead" : "badge_home_lead"
                        )
                    }
                    .padding(.horizontal, DS.Space.xs)
                    .padding(.vertical, 4)
                    .background(DS.ColorToken.groupedFill)
                    .clipShape(Capsule())
                    .frame(minWidth: 0)
                }
            }

            HStack(alignment: .top, spacing: DS.Space.sm) {
                metricColumn(
                    value: myMetricText,
                    unit: metricUnit,
                    tint: myColor,
                    alignment: .leading,
                    id: battleMode == .weight ? "label_home_week_me" : "label_home_distance_me"
                )
                if showsPartner {
                    metricColumn(
                        value: partnerMetricText,
                        unit: metricUnit,
                        tint: partnerColor,
                        alignment: .trailing,
                        id: battleMode == .weight ? "label_home_week_partner" : "label_home_distance_partner"
                    )
                }
            }

            HomeBattleSparkline(
                myValues: mySeries,
                partnerValues: partnerSeries,
                highlightedIndex: chartHighlightedIndex,
                domain: chartDomain,
                topLabel: chartTopLabel,
                bottomLabel: chartBottomLabel,
                myColor: myColor,
                partnerColor: partnerColor,
                xAxisLabels: chartAxisLabels
            )

            periodSegment
        }
        .padding(DS.Space.md)
        .dsHairlineCard()
        .accessibilityIdentifier("card_home_battle")
    }

    private var battleSegment: some View {
        HStack(spacing: 2) {
            ForEach(HomeBattleMode.allCases) { mode in
                let selected = mode == battleMode
                Button {
                    withAnimation(DS.Motion.spring) {
                        battleMode = mode
                    }
                } label: {
                    Text(mode.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(selected ? DS.ColorToken.homeInk : DS.ColorToken.homeMuted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(selected ? Color.white : Color.clear)
                        .clipShape(Capsule())
                        .overlay {
                            if selected {
                                Capsule()
                                    .stroke(DS.ColorToken.hairlineBorder, lineWidth: DS.Stroke.card)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(mode == .weight ? "segment_home_weight" : "segment_home_distance")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(DS.ColorToken.homeSegmentTrack)
        .clipShape(Capsule())
        .accessibilityIdentifier("segment_home_battle")
    }

    private var periodSegment: some View {
        HStack(spacing: 2) {
            ForEach(HomeBattlePeriod.allCases) { period in
                let selected = period == battlePeriod
                Button {
                    withAnimation(DS.Motion.spring) {
                        battlePeriod = period
                    }
                } label: {
                    Text(period.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(selected ? DS.ColorToken.homeInk : DS.ColorToken.homeMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(selected ? Color.white : Color.clear)
                        .clipShape(Capsule())
                        .overlay {
                            if selected {
                                Capsule()
                                    .stroke(DS.ColorToken.hairlineBorder, lineWidth: DS.Stroke.card)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("segment_home_period_\(period.rawValue)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(DS.ColorToken.homeSegmentTrack)
        .clipShape(Capsule())
        .accessibilityIdentifier("segment_home_period")
    }

    private func metricColumn(
        value: String,
        unit: String,
        tint: Color,
        alignment: HorizontalAlignment,
        id: String
    ) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Circle().fill(tint).frame(width: 8, height: 8)
                Text(value)
                    .font(.system(size: 32, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(DS.ColorToken.homeInk)
                    .accessibilityIdentifier(id)
                Text(unit)
                    .font(DS.FontToken.unit)
                    .foregroundStyle(DS.ColorToken.homeMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }

    private var journeyPairSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.sm) {
            HStack(alignment: .center, spacing: DS.Space.sm) {
                Text(HomeJourneyPreviewLayout.cardTitle)
                    .font(DS.FontToken.cardTitle)
                    .foregroundStyle(DS.ColorToken.homeInk)
                    .lineLimit(1)
                    .layoutPriority(1)
                courseMenu
                    .layoutPriority(1)
                if showsPartner {
                    NamePreservingPhrase(
                        name: pairJourney.partnerGapParts(partnerName: partnerDisplayName).name,
                        suffix: pairJourney.partnerGapParts(partnerName: partnerDisplayName).suffix,
                        font: DS.FontToken.caption,
                        tint: DS.ColorToken.homeMuted,
                        identifier: "label_home_journey_gap"
                    )
                    .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    Spacer(minLength: DS.Space.xs)
                }
            }

            HomeJourneyMiniMap(
                course: activeJourneyCourse,
                myDistanceKm: pairJourney.myDistanceKm,
                partnerDistanceKm: pairJourney.partnerDistanceKm,
                myName: myDisplayName,
                partnerName: partnerDisplayName,
                myColor: myColor,
                partnerColor: partnerColor,
                showsPartner: showsPartner
            )
            .id(activeJourneyCourse.id)
            .onTapGesture {
                model.openJourneyChallenge()
            }

            Rectangle()
                .fill(DS.ColorToken.separator)
                .frame(height: DS.Stroke.card)
                .accessibilityHidden(true)

            Button {
                model.openJourneyChallenge()
            } label: {
                HStack(spacing: DS.Space.xs) {
                    Text(journeyLinkTitle)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .font(DS.FontToken.caption)
                        .foregroundStyle(DS.ColorToken.homeInk)
                    Spacer(minLength: DS.Space.xs)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DS.ColorToken.homeMuted)
                }
                .padding(.vertical, 2)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("link_home_journey")
        }
        .padding(DS.Space.md)
        .dsHairlineCard(radius: HomeJourneyPreviewLayout.cardCornerRadius)
        .accessibilityIdentifier("card_home_journey")
        .accessibilityLabel("\(HomeJourneyPreviewLayout.cardTitle)、\(pairJourney.courseTitle)、\(pairJourney.partnerGapSummary(partnerName: partnerDisplayName))、\(journeyLinkTitle)")
    }

    private var courseMenu: some View {
        Menu {
            ForEach(model.snapshot.journey.activeCourses) { id in
                Button {
                    model.selectDisplayedJourneyCourse(id)
                } label: {
                    if id == model.snapshot.journey.selectedCourseID {
                        Label(id.title, systemImage: "checkmark")
                    } else {
                        Text(id.title)
                    }
                }
                .accessibilityIdentifier("menu_home_journey_course_\(id.rawValue)")
            }
            Divider()
            Button(HomeJourneyPreviewLayout.allCoursesTitle) {
                model.openJourneyChallenge()
            }
            .accessibilityIdentifier("menu_home_journey_all_courses")
        } label: {
            HStack(spacing: 4) {
                Text(pairJourney.courseTitle)
                    .font(DS.FontToken.caption)
                    .foregroundStyle(DS.ColorToken.homeInk)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(DS.ColorToken.homeMuted)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.white)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(DS.ColorToken.hairlineBorder, lineWidth: DS.Stroke.card)
            )
        }
        .accessibilityIdentifier("menu_home_journey_course")
        .accessibilityLabel(pairJourney.courseTitle)
    }

    private var mySeries: [Double?] {
        switch battleMode {
        case .weight:
            if let home = model.homeScreen { return home.listMyWeightSeries }
            return HomeDashboardMetrics.weightTrendSeries(
                period: battlePeriod,
                currentKg: model.snapshot.profile.weightKg,
                logs: model.snapshot.weightLogs,
                privacy: model.snapshot.profile.privacyLevel,
                startKg: model.snapshot.profile.monthStartWeightKg
            )
        case .distance:
            if let home = model.homeScreen { return home.listMyDistanceSeries }
            return HomeDashboardMetrics.distanceTrendSeries(
                period: battlePeriod,
                totalKm: myDistanceKm,
                weeklyKm: model.snapshot.myWeeklyDistanceKm,
                routes: model.snapshot.routes
            )
        }
    }

    private var partnerSeries: [Double?] {
        switch battleMode {
        case .weight:
            if let home = model.homeScreen { return showsPartner ? home.listPartnerWeightSeries : [] }
            return HomeDashboardMetrics.weightTrendSeries(
                period: battlePeriod,
                currentKg: model.snapshot.partner.currentWeightKg,
                logs: model.snapshot.partner.weightLogs,
                privacy: model.snapshot.partner.privacyLevel,
                startKg: model.snapshot.partner.monthStartWeightKg
            )
        case .distance:
            if let home = model.homeScreen { return showsPartner ? home.listPartnerDistanceSeries : [] }
            return HomeDashboardMetrics.distanceTrendSeries(
                period: battlePeriod,
                totalKm: partnerDistanceKm,
                weeklyKm: model.snapshot.partner.weeklyDistanceKm,
                routes: []
            )
        }
    }

    private var myMetricText: String {
        switch battleMode {
        case .weight:
            guard let delta = periodChange.myDeltaKg else { return "—" }
            return HomeDashboardMetrics.typographicNumber(delta)
        case .distance:
            return HomeDashboardMetrics.typographicNumber(myDistanceKm)
        }
    }

    private var partnerMetricText: String {
        switch battleMode {
        case .weight:
            guard let delta = periodChange.partnerDeltaKg else { return "—" }
            return HomeDashboardMetrics.typographicNumber(delta)
        case .distance:
            return HomeDashboardMetrics.typographicNumber(partnerDistanceKm)
        }
    }

    private var metricUnit: String {
        battleMode == .weight ? "kg" : "km"
    }

    private var journeyLinkTitle: String {
        HomeJourneyPreviewLayout.linkTitle(
            myName: myDisplayName,
            partnerName: partnerDisplayName,
            showsPartner: showsPartner
        )
    }

    private var leadParts: (name: String?, suffix: String) {
        switch battleMode {
        case .weight:
            return HomeDashboardMetrics.namedWeightLeadParts(
                myDelta: periodChange.myDeltaKg,
                partnerDelta: periodChange.partnerDeltaKg,
                myName: myDisplayName,
                partnerName: partnerDisplayName
            )
        case .distance:
            return DashboardMetrics.namedLeadParts(
                mine: myDistanceKm,
                partner: partnerDistanceKm,
                myName: myDisplayName,
                partnerName: partnerDisplayName
            )
        }
    }

    private var leadTint: Color {
        switch battleMode {
        case .weight:
            guard let lead = periodChange.leadKg else { return DS.ColorToken.homeMuted }
            if lead > 0 { return myColor }
            if lead < 0 { return partnerColor }
            return DS.ColorToken.homeMuted
        case .distance:
            let lead = DashboardMetrics.leadDeltaKm(
                mine: myDistanceKm,
                partner: partnerDistanceKm
            )
            if lead > 0 { return myColor }
            if lead < 0 { return partnerColor }
            return DS.ColorToken.homeMuted
        }
    }

    private var chartDomain: ClosedRange<Double> {
        let values = (mySeries + partnerSeries).compactMap { $0 }
        switch battleMode {
        case .weight:
            let minValue = min(values.min() ?? -0.6, -0.2)
            let maxValue = max(values.max() ?? 0, 0)
            return (minValue - 0.15)...(maxValue + 0.15)
        case .distance:
            let maxValue = max(values.max() ?? 1, 1)
            let top = max((maxValue * 1.15).rounded(.up), maxValue + 1)
            return 0...top
        }
    }

    private var chartTopLabel: String {
        switch battleMode {
        case .weight:
            return HomeDashboardMetrics.typographicNumber(chartDomain.upperBound)
        case .distance:
            return HomeDashboardMetrics.typographicNumber(chartDomain.upperBound, fractionDigits: 0)
        }
    }

    private var chartBottomLabel: String {
        switch battleMode {
        case .weight:
            return HomeDashboardMetrics.typographicNumber(chartDomain.lowerBound)
        case .distance:
            return "0"
        }
    }

    private var chartAxisLabels: [String] {
        if let home = model.homeScreen, !home.listSeriesDates.isEmpty {
            return HomeSummaryMapper.axisLabels(listDates: home.listSeriesDates)
        }
        return HomeDashboardMetrics.trendAxisLabels(
            period: battlePeriod,
            logs: model.snapshot.weightLogs
        )
    }

    private var chartHighlightedIndex: Int {
        if let home = model.homeScreen, !home.listSeriesDates.isEmpty {
            return home.listSeriesDates.count - 1
        }
        return HomeDashboardMetrics.trendHighlightedIndex(period: battlePeriod)
    }
}

/// 切り抜き後の領域がスクロール表示領域と交わるときだけアバターを動かす。
private struct HomeAvatarFigure: View {
    var gender: Gender
    var stage: AvatarStage
    var columnWidth: CGFloat
    var viewport: CGRect
    @State private var isVisible = true

    var body: some View {
        let canvas = HomePairLayout.figureCanvasSide(columnWidth: columnWidth)
        let visibleHeight = HomePairLayout.figureVisibleHeight(columnWidth: columnWidth)
        AvatarStillView(
            gender: gender,
            stage: stage,
            isVisible: isVisible,
            fadeBackground: DS.ColorToken.canvas
        )
            .frame(width: canvas, height: canvas)
            .offset(y: -canvas * HomePairLayout.figureTopCropRatio)
            .frame(width: columnWidth, height: visibleHeight, alignment: .top)
            .clipped()
            .avatarCroppedVisibility(viewport: viewport, isVisible: $isVisible)
    }
}
