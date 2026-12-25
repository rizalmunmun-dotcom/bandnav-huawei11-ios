import Foundation
import CoreLocation

enum BandNotificationFormatter {
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    // Exact title prefix for reroute matching the reference Huawei Band 11 photo.
    static let rerouteTitle = "🔁 Rute berubah"
    static let routeStartTitle = "🧭 Navigasi dimulai"
    static let arrivalTitle = "🏁 Tiba di tujuan"

    static func formatDistance(_ meters: CLLocationDistance) -> String {
        let clamped = max(0, meters)
        if clamped <= 25 {
            return "sekarang"
        }
        if clamped < 1000 {
            let rounded = Int((clamped / 10.0).rounded() * 10.0)
            if rounded >= 1000 {
                return "1.0 km"
            }
            return "\(max(10, rounded)) m"
        }
        let kilometers = clamped / 1000.0
        return String(format: "%.1f km", locale: posixLocale, kilometers)
    }

    static func formatBody(maneuver: ManeuverType, distanceMeters: CLLocationDistance, roadName: String?) -> String {
        if maneuver == .arrive {
            if let cleanRoad = cleanRoadName(roadName) {
                return "Tujuan di \(cleanRoad)"
            }
            return "Anda telah sampai di tujuan"
        }

        let distanceText = formatDistance(distanceMeters)
        let actionPart = "\(maneuver.shortLabel) \(distanceText)"

        if let cleanRoad = cleanRoadName(roadName) {
            return "\(actionPart) • \(cleanRoad)"
        }
        return actionPart
    }

    static func formatManeuver(
        step: ParsedStep,
        distanceMeters: CLLocationDistance
    ) -> BandNotificationPayload {
        if step.maneuver == .arrive {
            return BandNotificationPayload(
                title: arrivalTitle,
                body: formatBody(maneuver: .arrive, distanceMeters: 0, roadName: step.roadName)
            )
        }
        return BandNotificationPayload(
            title: "\(step.maneuver.emoji) \(step.maneuver.shortLabel)",
            body: formatBody(
                maneuver: step.maneuver,
                distanceMeters: distanceMeters,
                roadName: step.roadName
            )
        )
    }

    static func formatReroute(
        nextStep: ParsedStep,
        distanceMeters: CLLocationDistance
    ) -> BandNotificationPayload {
        BandNotificationPayload(
            title: rerouteTitle,
            body: formatBody(
                maneuver: nextStep.maneuver,
                distanceMeters: distanceMeters,
                roadName: nextStep.roadName
            )
        )
    }

    static func formatRouteStart(
        firstStep: ParsedStep,
        distanceMeters: CLLocationDistance
    ) -> BandNotificationPayload {
        BandNotificationPayload(
            title: routeStartTitle,
            body: formatBody(
                maneuver: firstStep.maneuver,
                distanceMeters: distanceMeters,
                roadName: firstStep.roadName
            )
        )
    }

    /// Parses localized Indonesian or English MapKit `MKRoute.Step.instructions`.
    static func parseInstruction(_ raw: String) -> ParsedStep {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        let maneuver = detectManeuver(from: lower)
        let roadName = extractRoadName(from: trimmed)

        return ParsedStep(
            maneuver: maneuver,
            roadName: roadName,
            rawInstruction: trimmed
        )
    }

    static func detectManeuver(from lower: String) -> ManeuverType {
        if lower.contains("tiba") || lower.contains("sampai") || lower.contains("arrive") || lower.contains("destination") {
            return .arrive
        }
        if lower.contains("putar balik") || lower.contains("u-turn") || lower.contains("uturn") || lower.contains("make a u") {
            return .uTurn
        }
        if lower.contains("bundaran") || lower.contains("roundabout") || lower.contains("traffic circle") {
            return .roundabout(exit: extractExitNumber(from: lower))
        }
        if lower.contains("belok tajam kiri") || lower.contains("sharp left") {
            return .sharpLeft
        }
        if lower.contains("belok tajam kanan") || lower.contains("sharp right") {
            return .sharpRight
        }
        if lower.contains("agak ke kiri") || lower.contains("tetap di kiri") || lower.contains("slight left") || lower.contains("keep left") || lower.contains("bear left") {
            return .slightLeft
        }
        if lower.contains("agak ke kanan") || lower.contains("tetap di kanan") || lower.contains("slight right") || lower.contains("keep right") || lower.contains("bear right") {
            return .slightRight
        }
        if lower.contains("belok kiri") || lower.contains("ke kiri") || lower.contains("turn left") || lower.hasPrefix("left ") {
            return .turnLeft
        }
        if lower.contains("belok kanan") || lower.contains("ke kanan") || lower.contains("turn right") || lower.hasPrefix("right ") {
            return .turnRight
        }
        if lower.contains("keluar") || lower.contains("exit") || lower.contains("take the ramp") {
            return .ramp
        }
        if lower.contains("gabung") || lower.contains("masuk") || lower.contains("merge") {
            return .merge
        }
        return .straight
    }

    static func extractRoadName(from raw: String) -> String? {
        // Common Indonesian and English prepositions preceding the target road name in MapKit.
        let patterns = [
            #"(?i)\b(?:onto|into|toward|towards|on|via)\s+(.+)$"#,
            #"(?i)\b(?:menuju|ke arah|ke|melalui|lewat|di)\s+(.+)$"#
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(raw.startIndex..<raw.endIndex, in: raw)
            if let match = regex.firstMatch(in: raw, options: [], range: range),
               let captureRange = Range(match.range(at: 1), in: raw) {
                let candidate = String(raw[captureRange])
                if let cleaned = cleanRoadName(candidate) {
                    return cleaned
                }
            }
        }

        // Fallback: if the instruction itself looks like a road name (e.g., "Jalan Raya Tonjong")
        let lower = raw.lowercased()
        if lower.hasPrefix("jalan ") || lower.hasPrefix("jl.") || lower.hasPrefix("jl ") || lower.hasPrefix("gang ") {
            return cleanRoadName(raw)
        }
        return nil
    }

    private static func extractExitNumber(from lower: String) -> Int? {
        let pattern = #"(\d+)(?:st|nd|rd|th)?\s*(?:exit|keluar)|(?:keluar|exit)\s*(?:ke-?|#)?(\d+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(lower.startIndex..<lower.endIndex, in: lower)
        guard let match = regex.firstMatch(in: lower, options: [], range: range) else { return nil }
        for group in 1...2 {
            if let capture = Range(match.range(at: group), in: lower),
               let value = Int(lower[capture]) {
                return value
            }
        }
        return nil
    }

    private static func cleanRoadName(_ input: String?) -> String? {
        guard var text = input?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }

        // Strip trailing periods and parenthetical guidance too long for a band screen
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: ".,;"))
        let leadingNoise = ["the ", "jalan yang ", "arah "]
        for noise in leadingNoise {
            if text.lowercased().hasPrefix(noise) {
                text = String(text.dropFirst(noise.count))
            }
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // Expand nothing, just avoid generic filler words left over from parsing
        let ignored: Set<String> = ["kiri", "kanan", "left", "right", "sini", "tujuan", "destination"]
        if ignored.contains(text.lowercased()) || text.isEmpty {
            return nil
        }
        return text
    }
}
