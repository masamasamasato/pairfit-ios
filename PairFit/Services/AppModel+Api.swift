import Foundation
import PairFitAPI

extension AppModel {
    func refreshRemote() async {
        if skipsApi { return }
        await loadMe()
        await refreshRest()
    }

    func refreshRest() async {
        if skipsApi { return }
        let generation = resetGeneration
        await loadPair()
        guard generation == resetGeneration, !accountDeleteServerDone else { return }
        await loadWeights()
        guard generation == resetGeneration, !accountDeleteServerDone else { return }
        await loadWalks()
        guard generation == resetGeneration, !accountDeleteServerDone else { return }
        await loadSpots()
        guard generation == resetGeneration, !accountDeleteServerDone else { return }
        await loadTravel()
    }

    func saveProfile(includeCurrentWeight: Bool = false) {
        profileEditID += 1
        profileSavePending += 1
        let body = ApiScreenMapper.meUpdate(from: snapshot.profile, includeCurrentWeight: includeCurrentWeight)
        let previous = profileSaveTask
        let generation = resetGeneration
        profileSaveTask = Task {
            await previous?.value
            guard generation == resetGeneration, !accountDeleteServerDone else {
                profileSavePending -= 1
                return
            }
            await persist()
            guard !skipsApi else {
                profileSavePending -= 1
                return
            }
            do {
                _ = try await api.updateMe(body: body)
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    profileSavePending -= 1
                    return
                }
                await persist()
            } catch {
                if (error as? ApiFault) == .accountDeleted {
                    noteRemoteWriteFailure(error, generation: generation)
                    profileSavePending -= 1
                    return
                }
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    profileSavePending -= 1
                    return
                }
                noteRemoteWriteFailure(error, generation: generation)
                await persist()
            }
            profileSavePending -= 1
        }
    }

    func selectCourse(_ id: JourneyCourseID, displayed: Bool) {
        guard !isResetting else {
            statusMessage = ApiConst.saveFailed
            return
        }
        courseFetchID += 1
        if skipsApi {
            applyCourseSelection(id, displayed: displayed)
            Task { await persist() }
            return
        }
        courseSelectPending += 1
        let previous = courseSelectTask
        let generation = resetGeneration
        courseSelectTask = Task {
            await previous?.value
            guard generation == resetGeneration, !accountDeleteServerDone else {
                courseSelectPending -= 1
                return
            }
            do {
                _ = try await api.selectTravelChallenge(courseId: id.rawValue)
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    courseSelectPending -= 1
                    return
                }
                applyCourseSelection(id, displayed: displayed)
                await persist()
            } catch {
                if (error as? ApiFault) == .accountDeleted {
                    noteRemoteWriteFailure(error, generation: generation)
                    courseSelectPending -= 1
                    return
                }
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    courseSelectPending -= 1
                    return
                }
                noteRemoteWriteFailure(error, generation: generation)
            }
            courseSelectPending -= 1
        }
    }

    func applyCourseSelection(_ id: JourneyCourseID, displayed: Bool) {
        courseFetchID += 1
        if displayed {
            snapshot.journey.selectDisplayedCourse(id)
        } else {
            snapshot.journey.select(id)
        }
        if var home = homeScreen {
            home.journeyCourseID = snapshot.journey.selectedCourseID.rawValue
            home.journeyMyKm = snapshot.journey.distance(for: snapshot.journey.selectedCourseID)
            home.journeyPartnerKm = snapshot.partner.journeyDistance(for: snapshot.journey.selectedCourseID)
            homeScreen = home
        }
    }

    func joinPair(code: String) async -> Bool {
        guard let trimmed = InviteCode.validated(code) else {
            statusMessage = InviteConst.invalidCodeToast
            return false
        }
        if skipsApi { return true }
        let generation = resetGeneration
        do {
            let pair = try await api.joinPair(body: PairJoinInput(invite_code: trimmed))
            guard generation == resetGeneration, !accountDeleteServerDone else { return false }
            pairFetchID += 1
            pairStatusFetchSeq += 1
            ApiScreenMapper.applyPair(pair, to: &snapshot)
            applyPairStatus(pair.pair_status, inviteCheckID: invitePairCheckID)
            await persist()
            guard generation == resetGeneration, !accountDeleteServerDone else { return false }
            Task { await refreshRest() }
            return true
        } catch {
            if (error as? ApiFault) == .accountDeleted {
                noteRemoteWriteFailure(error, generation: generation)
                return false
            }
            guard generation == resetGeneration, !accountDeleteServerDone else { return false }
            noteRemoteWriteFailure(error, generation: generation)
            return false
        }
    }

    func unlinkPair() {
        if skipsApi { return }
        let generation = resetGeneration
        pairFetchID += 1
        dismissWeeklyResult()
        Task {
            do {
                let pair = try await api.deletePair()
                guard generation == resetGeneration, !accountDeleteServerDone else { return }
                pairFetchID += 1
                pairStatusFetchSeq += 1
                ApiScreenMapper.applyPair(pair, to: &snapshot)
                applyPairStatus(pair.pair_status, inviteCheckID: invitePairCheckID)
                snapshot.partner.journeyDistancesKm = [:]
                snapshot.partner.weeklyDistanceKm = 0
                snapshot.partner.monthlyDistanceKm = 0
                snapshot.partner.lifetimeDistanceKm = 0
                if var home = homeScreen {
                    home.hasPartner = false
                    home.partnerName = ProfileIdentity.fallbackPartnerName
                    home.listPartnerWeightSeries = []
                    home.listPartnerDistanceSeries = []
                    home.partnerDistanceKm = 0
                    home.journeyPartnerKm = nil
                    homeScreen = home
                }
                await persist()
            } catch {
                if (error as? ApiFault) == .accountDeleted {
                    noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                    return
                }
                guard generation == resetGeneration, !accountDeleteServerDone else { return }
                noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
            }
        }
    }

    func walkRemoteID(for id: UUID) -> String? {
        mapWalkID[id] ?? snapshot.routes.first(where: { $0.id == id })?.remoteID
    }

    func loadWalk(id: UUID) async {
        if skipsApi { return }
        guard let walkId = walkRemoteID(for: id) else { return }
        guard !hiddenWalkRemoteIDs.contains(walkId) else { return }
        let generation = resetGeneration
        let spotFetchGeneration = spotEditGeneration
        do {
            let detail = try await api.getWalk(walkId: walkId)
            guard acceptsRemoteFetch(generation) else { return }
            guard !hiddenWalkRemoteIDs.contains(walkId) else { return }
            guard let index = snapshot.routes.firstIndex(where: { $0.id == id }) else { return }
            let visibleSpots = (detail.spots ?? []).filter { !hiddenSpotRemoteIDs.contains($0.spot_id) }
            for remote in visibleSpots {
                var spot = ApiScreenMapper.keptSpot(ApiScreenMapper.spot(from: remote), existing: snapshot.spots)
                mapSpotID[spot.id] = remote.spot_id
                if let spotIndex = snapshot.spots.firstIndex(where: { $0.id == spot.id || $0.remoteID == remote.spot_id }) {
                    if spotEditedDuringFetch(snapshot.spots[spotIndex].id, started: spotFetchGeneration) {
                        spot = spotKeepingLocalEdit(spot, local: snapshot.spots[spotIndex])
                    }
                    snapshot.spots[spotIndex] = spot
                } else {
                    snapshot.spots.append(spot)
                }
            }
            ApiScreenMapper.applyWalk(detail, to: &snapshot.routes[index])
            snapshot.routes[index].spotIDs = visibleSpots.map {
                ApiScreenMapper.localSpotID(remoteID: $0.spot_id, spots: snapshot.spots)
            }
            dropHiddenRecords()
        } catch {
            return
        }
    }

    func spotEditedDuringFetch(_ id: UUID, started: [UUID: Int]) -> Bool {
        (spotEditGeneration[id] ?? 0) != (started[id] ?? 0)
    }

    func spotKeepingLocalEdit(_ remote: FavoriteSpot, local: FavoriteSpot) -> FavoriteSpot {
        var kept = remote
        kept.name = local.name
        kept.memo = local.memo
        kept.photoFileNames = local.photoFileNames
        kept.photoKeys = local.photoKeys
        return kept
    }

    func requestPhotoUpload(spotID: UUID?) async -> Bool {
        if skipsApi { return true }
        let generation = resetGeneration
        do {
            _ = try await api.createPresignedUpload(
                body: PresignedUploadInput(
                    media_type: .photo,
                    content_type: .imageJpeg,
                    spot_id: spotID.flatMap { mapSpotID[$0] }
                )
            )
            guard generation == resetGeneration, !accountDeleteServerDone else { return false }
            return true
        } catch {
            if (error as? ApiFault) == .accountDeleted {
                noteRemoteWriteFailure(error, generation: generation)
                return false
            }
            guard generation == resetGeneration, !accountDeleteServerDone else { return false }
            noteRemoteWriteFailure(error, generation: generation)
            return false
        }
    }

    func loadMe() async {
        if skipsApi { return }
        guard profileSavePending == 0 else { return }
        let generation = resetGeneration
        let editID = profileEditID
        let startedWeightDays = weightDayGeneration
        let startedWeightPending = pendingWeightDays
        let pairID = pairFetchID
        let inviteCheckID = invitePairCheckID
        pairStatusFetchSeq += 1
        let fetchSeq = pairStatusFetchSeq
        beginInvitePairCheck(inviteCheckID)
        var pairCheckFailed = false
        defer {
            endInvitePairCheck(inviteCheckID)
            if pairCheckFailed {
                markPairStatusFetchFailed(startedCheckID: inviteCheckID)
            }
        }
        do {
            let me = try await api.getMe()
            guard acceptsRemoteFetch(generation) else { return }
            guard profileEditID == editID, profileSavePending == 0 else { return }
            applyMeKeepingWeight(
                me,
                startedWeightDays: startedWeightDays,
                startedWeightPending: startedWeightPending,
                startedPairFetchID: pairID,
                startedInviteCheckID: inviteCheckID,
                startedPairStatusSeq: fetchSeq
            )
        } catch ApiFault.accountDeleted {
            await clearLocalDataAfterAccountDeleted(expectedGeneration: generation)
            guard !shouldSkipStaleAccountDeletionClear(generation) else { return }
            noteDeletionResumeLaunchState()
        } catch {
            guard acceptsRemoteFetch(generation) else { return }
            handleMeFailure(error)
            pairCheckFailed = true
        }
    }

    func applyMeKeepingWeight(
        _ me: Me,
        startedWeightDays: [String: Int],
        startedWeightPending: [String: Int],
        startedPairFetchID: Int,
        startedInviteCheckID: Int,
        startedPairStatusSeq: Int
    ) {
        let localWeightKg = snapshot.profile.weightKg
        ApiScreenMapper.applyMe(me, to: &snapshot)
        if pairFetchID == startedPairFetchID,
           InvitePairStatusPresentation.acceptsPairFetch(
            startedSeq: startedPairStatusSeq,
            currentSeq: pairStatusFetchSeq
           ) {
            applyPairStatus(me.pair_status, inviteCheckID: startedInviteCheckID)
        }
        if weightDayGeneration != startedWeightDays
            || pendingWeightDays != startedWeightPending
            || !pendingWeightDays.isEmpty {
            snapshot.profile.weightKg = localWeightKg
        }
    }

    func handleMeFailure(_ error: Swift.Error) {
        if hasAccountDeletionCredentials {
            return
        }
        if let fault = error as? ApiFault, fault == .badStatus(ApiConst.notFoundStatus) {
            snapshot.hasCompletedOnboarding = false
        }
    }

    @discardableResult
    private func loadPair() async -> Bool {
        let generation = resetGeneration
        let pairID = pairFetchID
        let inviteCheckID = invitePairCheckID
        pairStatusFetchSeq += 1
        let fetchSeq = pairStatusFetchSeq
        beginInvitePairCheck(inviteCheckID)
        var pairCheckFailed = false
        defer {
            endInvitePairCheck(inviteCheckID)
            if pairCheckFailed {
                markPairStatusFetchFailed(startedCheckID: inviteCheckID)
            }
        }
        do {
            let pair = try await api.getPair()
            guard acceptsRemoteFetch(generation) else { return false }
            guard pairFetchID == pairID else { return false }
            guard InvitePairStatusPresentation.acceptsPairFetch(
                startedSeq: fetchSeq,
                currentSeq: pairStatusFetchSeq
            ) else { return false }
            guard InvitePairStatusPresentation.acceptsPairStatus(
                startedCheckID: inviteCheckID,
                currentCheckID: invitePairCheckID
            ) else { return false }
            ApiScreenMapper.applyPair(pair, to: &snapshot)
            applyPairStatus(pair.pair_status, inviteCheckID: inviteCheckID)
            return true
        } catch {
            pairCheckFailed = true
            return false
        }
    }

    @discardableResult
    func refreshPairStatus() async -> Bool {
        if skipsApi {
            pairStatusReady = true
            pairStatusFetchFailed = false
            if pendingInviteCode != nil {
                invitePairStatusConfirmed = true
            }
            return true
        }
        return await loadPair()
    }

    private func beginInvitePairCheck(_ checkID: Int) {
        invitePairCheckInFlight[checkID, default: 0] += 1
    }

    private func endInvitePairCheck(_ checkID: Int) {
        invitePairCheckInFlight[checkID, default: 0] -= 1
    }

    func loadWeights() async {
        if skipsApi { return }
        let generation = resetGeneration
        let startedDays = weightDayGeneration
        let startedPending = Set(pendingWeightDays.keys)
        let editID = profileEditID
        let startedProfileSave = profileSavePending
        do {
            let history = try await api.listWeights(period: HomeBattlePeriod.month.rawValue)
            guard acceptsRemoteFetch(generation) else { return }
            let local = snapshot.weightLogs.filter { !snapshot.demoSeedIDSet.contains($0.id.uuidString) }
            let localWeightKg = snapshot.profile.weightKg
            let localMonthStartKg = snapshot.profile.monthStartWeightKg
            let localTargetKg = snapshot.profile.targetWeightKg
            let serverLogs = history.records.compactMap { record -> WeightLog? in
                guard let date = ApiTime.date(day: record.recorded_date) else { return nil }
                return WeightLog(id: ApiId.uuid(from: record.recorded_date), date: date, weightKg: record.weight_kg)
            }
            let serverDays = Set(history.records.map(\.recorded_date))
            hiddenWeightDays = hiddenWeightDays.intersection(serverDays)
            let protectedDays = ApiScreenMapper.protectedWeightDays(
                pending: Set(pendingWeightDays.keys),
                startedPending: startedPending,
                startedDays: startedDays,
                currentDays: weightDayGeneration
            )
            ApiScreenMapper.applyWeights(history, to: &snapshot)
            if profileEditID != editID || profileSavePending != startedProfileSave || profileSavePending > 0 {
                snapshot.profile.targetWeightKg = localTargetKg
            }
            snapshot.weightLogs = ApiScreenMapper.mergedWeights(
                server: serverLogs,
                local: local,
                pendingDays: protectedDays,
                hiddenDays: hiddenWeightDays
            )
            if snapshot.weightLogs.isEmpty {
                if !local.isEmpty {
                    snapshot.profile.weightKg = localWeightKg
                    snapshot.profile.monthStartWeightKg = localMonthStartKg
                }
            } else if !protectedDays.isEmpty || !hiddenWeightDays.isEmpty || snapshot.weightLogs.contains(where: {
                !serverDays.contains(ApiTime.day($0.date))
            }) {
                refreshWeightFromLogs()
            }
            await persist()
        } catch {
            return
        }
    }

    func loadWalks() async {
        if skipsApi { return }
        let generation = resetGeneration
        walkListFetchID += 1
        let fetchID = walkListFetchID
        do {
            let knownRemoteIDs = Set(snapshot.routes.compactMap(\.remoteID))
            let listWalks = try await api.listWalks()
            guard acceptsRemoteFetch(generation) else { return }
            guard walkListFetchID == fetchID else { return }
            let existing = snapshot.routes
            var mapNext: [UUID: String] = [:]
            var merged = listWalks.compactMap { summary -> WalkRoute? in
                guard let route = ApiScreenMapper.walkRoute(from: summary) else { return nil }
                let kept = ApiScreenMapper.mergedWalk(route, cached: ApiScreenMapper.cachedWalk(for: route, in: existing))
                mapNext[kept.id] = summary.walk_id
                return kept
            }
            let remoteIDs = Set(listWalks.map(\.walk_id))
            hiddenWalkRemoteIDs = hiddenWalkRemoteIDs.intersection(remoteIDs)
            merged = ApiScreenMapper.walksVisible(merged, hiddenRemoteIDs: hiddenWalkRemoteIDs)
            let localOnly = ApiScreenMapper.localWalksToKeep(
                existing,
                remoteIDs: remoteIDs,
                creatingIDs: creatingWalkIDs,
                knownRemoteIDs: knownRemoteIDs,
                demoIDs: snapshot.demoSeedIDSet
            )
            for route in localOnly {
                if let remoteID = route.remoteID {
                    mapNext[route.id] = remoteID
                }
            }
            snapshot.routes = localOnly + merged
            mapWalkID = mapNext.filter { !hiddenWalkRemoteIDs.contains($0.value) }
            dropHiddenRecords()
            reapplyHealthKitIfNeeded()
            await persist()
        } catch {
            return
        }
    }

    func loadSpots() async {
        if skipsApi { return }
        let generation = resetGeneration
        let startedEdits = spotEditGeneration
        spotListFetchID += 1
        let fetchID = spotListFetchID
        do {
            let knownRemoteIDs = Set(snapshot.spots.compactMap(\.remoteID))
            let listSpots = try await api.listSpots()
            guard acceptsRemoteFetch(generation) else { return }
            guard spotListFetchID == fetchID else { return }
            let existing = snapshot.spots
            var mapNext: [UUID: String] = [:]
            let remoteSpots = listSpots.map { remote in
                var spot = ApiScreenMapper.keptSpot(ApiScreenMapper.spot(from: remote), existing: existing)
                if let local = existing.first(where: { $0.id == spot.id }),
                   spotEditedDuringFetch(local.id, started: startedEdits) {
                    spot = spotKeepingLocalEdit(spot, local: local)
                }
                mapNext[spot.id] = remote.spot_id
                return spot
            }
            let remoteIDs = Set(listSpots.map(\.spot_id))
            hiddenSpotRemoteIDs = hiddenSpotRemoteIDs.intersection(remoteIDs)
            let visibleRemoteSpots = ApiScreenMapper.spotsVisible(remoteSpots, hiddenRemoteIDs: hiddenSpotRemoteIDs)
            let localOnly = ApiScreenMapper.localSpotsToKeep(
                existing,
                remoteIDs: remoteIDs,
                creatingIDs: creatingSpotIDs,
                knownRemoteIDs: knownRemoteIDs,
                demoIDs: snapshot.demoSeedIDSet
            )
            for spot in localOnly {
                if let remoteID = spot.remoteID {
                    mapNext[spot.id] = remoteID
                }
            }
            snapshot.spots = localOnly + visibleRemoteSpots
            mapSpotID = mapNext.filter { !hiddenSpotRemoteIDs.contains($0.value) }
            for index in snapshot.routes.indices {
                snapshot.routes[index].spotIDs = snapshot.routes[index].spotIDs.map { id in
                    if snapshot.spots.contains(where: { $0.id == id }) { return id }
                    return snapshot.spots.first { ApiId.uuid(from: $0.remoteID ?? "") == id }?.id ?? id
                }
            }
            dropHiddenRecords()
            await persist()
        } catch {
            return
        }
    }

    func loadTravel() async {
        if skipsApi { return }
        let generation = resetGeneration
        let selectionID = courseFetchID
        let pairID = pairFetchID
        travelFetchID += 1
        let fetchID = travelFetchID
        let startedWalks = walkChangeID
        do {
            let listCourses = try await api.listTravelChallenges()
            guard acceptsRemoteFetch(generation) else { return }
            guard travelFetchID == fetchID else { return }
            guard acceptsPairFetch(pairID) else { return }
            if shouldReloadTravel(startedWalkChange: startedWalks) {
                await loadTravel()
                return
            }
            let selected = snapshot.journey.selectedCourseID
            let active = snapshot.journey.activeCourseIDs
            ApiScreenMapper.applyTravel(listCourses, to: &snapshot)
            if courseFetchID != selectionID {
                snapshot.journey.selectedCourseID = selected
                snapshot.journey.activeCourseIDs = active
            }
        } catch {
            return
        }
    }
}
