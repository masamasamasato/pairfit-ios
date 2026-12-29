import UIKit
import XCTest
@testable import FutariWalk

final class SpotPersistenceTests: XCTestCase {
    func testLegacySpotJSONWithoutPhotosStillLoads() throws {
        let json = """
        {
          "id": "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE",
          "name": "いつもの公園",
          "memo": "夕方の風が気持ちいいコース",
          "point": { "latitude": 35.6812, "longitude": 139.7671 },
          "createdAt": "2026-12-01T09:00:00Z"
        }
        """.data(using: .utf8)!

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let spot = try decoder.decode(FavoriteSpot.self, from: json)

        XCTAssertEqual(spot.name, "いつもの公園")
        XCTAssertEqual(spot.memo, "夕方の風が気持ちいいコース")
        XCTAssertEqual(spot.photoFileNames, [])
    }

    func testMemoAndPhotosRoundTripThroughJSON() throws {
        let spot = FavoriteSpot(
            name: "川沿いのベンチ",
            memo: FavoriteSpot.demoMemo,
            point: GeoPoint(latitude: 35.6812, longitude: 139.7671),
            photoFileNames: ["bench.jpg", "path.jpg"]
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(spot)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(FavoriteSpot.self, from: data)

        XCTAssertEqual(decoded.memo, FavoriteSpot.demoMemo)
        XCTAssertEqual(decoded.photoFileNames, ["bench.jpg", "path.jpg"])
    }

    func testPhotoStoreSavesLoadsAndDeletes() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("spot-photos-\(UUID().uuidString)", isDirectory: true)
        let store = SpotPhotoStore(directory: directory)
        let image = Self.sampleImage(color: .systemOrange)

        let fileName = try store.saveJPEG(image, fileName: "sample.jpg")
        XCTAssertEqual(fileName, "sample.jpg")
        XCTAssertNotNil(store.image(named: fileName))

        store.delete(fileName)
        XCTAssertNil(store.image(named: fileName))
    }

    func testSnapshotSaveAndReloadKeepsMemoAndPhotos() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("spot-sync-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))

        let photoName = try store.saveJPEG(Self.sampleImage(color: .systemTeal), fileName: "walk.jpg")
        var snapshot = CoupleSnapshot.demo
        snapshot.spots = [
            FavoriteSpot(
                name: "川沿いのベンチ",
                memo: "最初のメモ",
                point: GeoPoint(latitude: 35.6812, longitude: 139.7671),
                photoFileNames: [photoName]
            )
        ]
        snapshot.spots[0].memo = FavoriteSpot.demoMemo
        snapshot.spots[0].photoFileNames.append("extra.jpg")
        _ = try store.saveJPEG(Self.sampleImage(color: .systemPink), fileName: "extra.jpg")

        try await sync.saveSnapshot(snapshot)
        let reloaded = try await sync.loadSnapshot()

        XCTAssertEqual(reloaded.spots.count, 1)
        XCTAssertEqual(reloaded.spots[0].memo, FavoriteSpot.demoMemo)
        XCTAssertEqual(reloaded.spots[0].photoFileNames, [photoName, "extra.jpg"])
        XCTAssertNotNil(store.image(named: photoName))
        XCTAssertNotNil(store.image(named: "extra.jpg"))

        snapshot.spots[0].photoFileNames.removeAll { $0 == "extra.jpg" }
        store.delete("extra.jpg")
        try await sync.saveSnapshot(snapshot)
        let afterDelete = try await sync.loadSnapshot()

        XCTAssertEqual(afterDelete.spots[0].photoFileNames, [photoName])
        XCTAssertNil(store.image(named: "extra.jpg"))
    }

    @MainActor
    func testAppModelUpdatesMemoPhotosAndDeletesSpot() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("spot-model-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let model = AppModel(sync: sync, photoStore: store)
        model.snapshot.spots = []

        model.pinSpot(at: GeoPoint(latitude: 35.681236, longitude: 139.767125))
        XCTAssertEqual(model.snapshot.spots.first?.name, FavoriteSpot.defaultName)
        XCTAssertEqual(model.snapshot.spots.first?.memo, "")

        guard var spot = model.snapshot.spots.first else {
            return XCTFail("ピン留めしたスポットがありません")
        }
        let photoName = try model.saveSpotPhoto(Self.sampleImage(color: .systemOrange))
        spot.memo = FavoriteSpot.demoMemo
        spot.photoFileNames = [photoName]
        model.updateSpot(spot)

        XCTAssertEqual(model.snapshot.spots.first?.memo, FavoriteSpot.demoMemo)
        XCTAssertEqual(model.snapshot.spots.first?.photoFileNames, [photoName])
        XCTAssertNotNil(store.image(named: photoName))

        spot.photoFileNames = []
        model.updateSpot(spot)
        XCTAssertEqual(model.snapshot.spots.first?.photoFileNames, [])
        XCTAssertNil(store.image(named: photoName))

        model.deleteSpot(id: spot.id)
        XCTAssertTrue(model.snapshot.spots.isEmpty)

        await model.persist()
        let reloaded = try await sync.loadSnapshot()
        XCTAssertTrue(reloaded.spots.isEmpty)
    }

    private static func sampleImage(color: UIColor) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24))
        return renderer.image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 24, height: 24))
        }
    }
}
