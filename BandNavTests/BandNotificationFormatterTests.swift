import XCTest
@testable import BandNav

final class BandNotificationFormatterTests: XCTestCase {
    func testExactReferencePhotoPayload() {
        let step = ParsedStep(
            maneuver: .straight,
            roadName: "Jalan Raya Tonjong",
            rawInstruction: "Lurus ke Jalan Raya Tonjong"
        )
        let payload = BandNotificationFormatter.formatReroute(nextStep: step, distanceMeters: 1600)

        XCTAssertEqual(payload.title, "🔁 Rute berubah")
        XCTAssertEqual(payload.body, "Lurus 1.6 km • Jalan Raya Tonjong")
    }

    func testDistanceFormatting() {
        XCTAssertEqual(BandNotificationFormatter.formatDistance(15), "sekarang")
        XCTAssertEqual(BandNotificationFormatter.formatDistance(246), "250 m")
        XCTAssertEqual(BandNotificationFormatter.formatDistance(999), "1.0 km")
        XCTAssertEqual(BandNotificationFormatter.formatDistance(1000), "1.0 km")
        XCTAssertEqual(BandNotificationFormatter.formatDistance(1640), "1.6 km")
    }

    func testParseIndonesianInstruction() {
        let parsed = BandNotificationFormatter.parseInstruction("Belok kanan ke Jalan Raya Tonjong")
        XCTAssertEqual(parsed.maneuver, .turnRight)
        XCTAssertEqual(parsed.roadName, "Jalan Raya Tonjong")

        let formatted = BandNotificationFormatter.formatManeuver(step: parsed, distanceMeters: 200)
        XCTAssertEqual(formatted.title, "➡️ Belok kanan")
        XCTAssertEqual(formatted.body, "Belok kanan 200 m • Jalan Raya Tonjong")
    }

    func testParseEnglishInstruction() {
        let parsed = BandNotificationFormatter.parseInstruction("Turn left onto Jalan Pemuda")
        XCTAssertEqual(parsed.maneuver, .turnLeft)
        XCTAssertEqual(parsed.roadName, "Jalan Pemuda")
    }

    func testParseRoundaboutWithExit() {
        let parsed = BandNotificationFormatter.parseInstruction("At the roundabout, take the 2nd exit onto Jl. Sudirman")
        XCTAssertEqual(parsed.maneuver, .roundabout(exit: 2))
        XCTAssertEqual(parsed.roadName, "Jl. Sudirman")

        let colloquial = BandNotificationFormatter.parseInstruction("Di bunderan keluar ke-1 ke Jalan Pemuda")
        XCTAssertEqual(colloquial.maneuver, .roundabout(exit: 1))
        XCTAssertEqual(colloquial.roadName, "Jalan Pemuda")
    }

    func testArrowStylesMakeArrowsClearerAndLarger() {
        let step = ParsedStep(
            maneuver: .turnRight,
            roadName: "Jalan Pemuda",
            rawInstruction: "Belok kanan ke Jalan Pemuda"
        )

        let banner = BandNotificationFormatter.formatManeuver(step: step, distanceMeters: 200, style: .bannerRow)
        XCTAssertEqual(banner.title, "➡️ BELOK KANAN")
        XCTAssertEqual(banner.body, "➡️ ➡️ ➡️  Belok kanan 200 m\nJalan Pemuda")

        let doubled = BandNotificationFormatter.formatManeuver(step: step, distanceMeters: 200, style: .doubleEmoji)
        XCTAssertEqual(doubled.title, "➡️➡️ BELOK KANAN")
        XCTAssertEqual(doubled.body, "Belok kanan 200 m • Jalan Pemuda")

        let classic = BandNotificationFormatter.formatManeuver(step: step, distanceMeters: 200, style: .classic)
        XCTAssertEqual(classic.title, "➡️ Belok kanan")
        XCTAssertEqual(classic.body, "Belok kanan 200 m • Jalan Pemuda")
    }

    func testRoundaboutFilter() {
        let roundaboutStep = ParsedStep(maneuver: .roundabout(exit: 2), roadName: "Jl. Sudirman", rawInstruction: "")
        let rightTurnStep = ParsedStep(maneuver: .turnRight, roadName: "Jl. Pemuda", rawInstruction: "")

        XCTAssertTrue(BandNotificationFormatter.shouldSendNotification(for: roundaboutStep.maneuver, notifyRoundabouts: true))
        XCTAssertFalse(BandNotificationFormatter.shouldSendNotification(for: roundaboutStep.maneuver, notifyRoundabouts: false))
        XCTAssertTrue(BandNotificationFormatter.shouldSendNotification(for: rightTurnStep.maneuver, notifyRoundabouts: false))

        let route = [roundaboutStep, rightTurnStep]
        XCTAssertEqual(BandNotificationFormatter.firstEligibleStepIndex(in: route, notifyRoundabouts: true), 0)
        XCTAssertEqual(BandNotificationFormatter.firstEligibleStepIndex(in: route, notifyRoundabouts: false), 1)
        XCTAssertNil(BandNotificationFormatter.firstEligibleStepIndex(in: [roundaboutStep], notifyRoundabouts: false))
    }

    func testMapsURLParserCoordinates() {
        let plain = MapsURLParser.parse("-6.2088, 106.8456")
        XCTAssertNotNil(plain)
        XCTAssertEqual(plain!.coordinate.latitude, -6.2088, accuracy: 0.0001)
        XCTAssertEqual(plain!.coordinate.longitude, 106.8456, accuracy: 0.0001)

        let apple = MapsURLParser.parse("https://maps.apple.com/?ll=-6.1754,106.8272&q=Monas")
        XCTAssertNotNil(apple)
        XCTAssertEqual(apple?.label, "Monas")
        XCTAssertEqual(apple!.coordinate.latitude, -6.1754, accuracy: 0.0001)

        let googlePin = MapsURLParser.parse("https://www.google.com/maps/place/Jalan+Raya+Tonjong/@-6.3000,106.7000,17z/data=!3d-6.3123!4d106.7456")
        XCTAssertNotNil(googlePin)
        XCTAssertEqual(googlePin?.label, "Jalan Raya Tonjong")
        XCTAssertEqual(googlePin!.coordinate.latitude, -6.3123, accuracy: 0.0001)
        XCTAssertEqual(googlePin!.coordinate.longitude, 106.7456, accuracy: 0.0001)

        let sharedText = "Jalan Raya Tonjong\nhttps://maps.app.goo.gl/abc123XYZ"
        XCTAssertEqual(MapsURLParser.firstURLString(in: sharedText), "https://maps.app.goo.gl/abc123XYZ")
    }
}
