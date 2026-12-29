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
        await loadPair()
        await loadWeights()
        await loadWalks()
        await loadSpots()
        await loadTravel()
    }

    func saveProfile() {
        if skipsApi {
            Task { await persist() }
            return
        }
        Task {
            do {
                _ = try await api.updateMe(body: ApiScreenMapper.meUpdate(from: snapshot.profile))
                await persist()
            } catch {
                statusMessage = ApiConst.saveFailed
                await persist()
            }
        }
    }

    func selectCourse(_ id: JourneyCourseID, displayed: Bool) {
        if displayed {
            snapshot.journey.selectDisplayedCourse(id)
        } else {
            snapshot.journey.select(id)
        }
        if skipsApi {
            Task { await persist() }
            return
        }
        Task {
            do {
                _ = try await api.selectTravelChallenge(courseId: id.rawValue)
                await persist()
            } catch {
                statusMessage = ApiConst.saveFailed
            }
        }
    }

    func joinPair(code: String) async -> Bool {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        if skipsApi { return true }
        do {
            let pair = try await api.joinPair(body: PairJoinInput(invite_code: trimmed))
            ApiScreenMapper.applyPair(pair, to: &snapshot)
            await persist()
            return true
        } catch {
            statusMessage = ApiConst.saveFailed
            return false
        }
    }

    func unlinkPair() {
        if skipsApi { return }
        Task {
            do {
                _ = try await api.deletePair()
                snapshot.profile.partnerName = "パートナー"
                snapshot.partner.displayName = "パートナー"
                await persist()
            } catch {
                statusMessage = ApiConst.deleteFailed
            }
        }
    }

    func loadWalk(id: UUID) async {
        if skipsApi { return }
        guard let walkId = mapWalkID[id] else { return }
        do {
            let detail = try await api.getWalk(walkId: walkId)
            guard let index = snapshot.routes.firstIndex(where: { $0.id == id }) else { return }
            ApiScreenMapper.applyWalk(detail, to: &snapshot.routes[index])
            if let spots = detail.spots {
                for remote in spots {
                    let spot = ApiScreenMapper.spot(from: remote)
                    mapSpotID[spot.id] = remote.spot_id
                    if let spotIndex = snapshot.spots.firstIndex(where: { $0.id == spot.id }) {
                        snapshot.spots[spotIndex] = spot
                    } else {
                        snapshot.spots.append(spot)
                    }
                }
            }
        } catch {
            return
        }
    }

    func requestPhotoUpload(spotID: UUID?) async -> Bool {
        if skipsApi { return true }
        do {
            _ = try await api.createPresignedUpload(
                body: PresignedUploadInput(
                    media_type: .photo,
                    content_type: .imageJpeg,
                    spot_id: spotID.flatMap { mapSpotID[$0] }
                )
            )
            return true
        } catch {
            statusMessage = ApiConst.saveFailed
            return false
        }
    }

    func loadMe() async {
        do {
            let me = try await api.getMe()
            ApiScreenMapper.applyMe(me, to: &snapshot)
        } catch {
            return
        }
    }

    private func loadPair() async {
        do {
            let pair = try await api.getPair()
            ApiScreenMapper.applyPair(pair, to: &snapshot)
        } catch {
            return
        }
    }

    func loadWeights() async {
        if skipsApi { return }
        do {
            let history = try await api.listWeights(period: HomeBattlePeriod.month.rawValue)
            ApiScreenMapper.applyWeights(history, to: &snapshot)
        } catch {
            return
        }
    }

    func loadWalks() async {
        if skipsApi { return }
        do {
            let listWalks = try await api.listWalks()
            let cached = Dictionary(snapshot.routes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            var mapNext: [UUID: String] = [:]
            snapshot.routes = listWalks.compactMap { summary in
                guard let route = ApiScreenMapper.walkRoute(from: summary) else { return nil }
                mapNext[route.id] = summary.walk_id
                return ApiScreenMapper.mergedWalk(route, cached: cached[route.id])
            }
            mapWalkID = mapNext
        } catch {
            return
        }
    }

    func loadSpots() async {
        if skipsApi { return }
        do {
            let listSpots = try await api.listSpots()
            var mapNext: [UUID: String] = [:]
            snapshot.spots = listSpots.map { remote in
                let spot = ApiScreenMapper.spot(from: remote)
                mapNext[spot.id] = remote.spot_id
                return spot
            }
            mapSpotID = mapNext
        } catch {
            return
        }
    }

    func loadTravel() async {
        if skipsApi { return }
        do {
            let listCourses = try await api.listTravelChallenges()
            ApiScreenMapper.applyTravel(listCourses, to: &snapshot)
        } catch {
            return
        }
    }
}
