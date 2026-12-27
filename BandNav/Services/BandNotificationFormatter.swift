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

    static func formatDurationMinutes(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((max(0, seconds) / 60.0).rounded()))
        return "\(minutes) mnt"
    }

    static func formatETA(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = posixLocale
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func formatDisplayStyle(
        _ snapshot: NavigationSnapshot,
        displayStyle: BandDisplayStyle,
        arrowStyle: ArrowStyle = .bannerRow,
        isReroute: Bool = false,
        isStart: Bool = false
    ) -> BandNotificationPayload {
        let step = snapshot.currentStep
        let maneuver = step.maneuver
        let road = cleanRoadName(step.roadName) ?? "Tujuan"
        let distText = formatDistance(snapshot.distanceToTurnMeters)

        if maneuver == .arrive {
            return formatManeuver(step: step, distanceMeters: 0, style: arrowStyle)
        }

        let arrowToken: String = {
            switch arrowStyle {
            case .bannerRow: return maneuver.emoji
            case .doubleEmoji: return maneuver.doubleEmoji
            case .classic: return maneuver.emoji
            }
        }()

        let prefixTag: String? = {
            if isReroute { return "🔁 RUTE BERUBAH" }
            if isStart { return "🧭 MULAI" }
            return nil
        }()

        let nextLine: String? = {
            guard let next = snapshot.nextStep else { return nil }
            let nextDist = snapshot.nextStepDistanceMeters.map(formatDistance) ?? ""
            let distPart = nextDist.isEmpty ? "" : "\(nextDist): "
            return "Lalu \(next.maneuver.emoji) \(distPart)\(next.maneuver.shortLabel.lowercased())"
        }()

        let summaryLine: String? = {
            var parts: [String] = []
            if let remTime = snapshot.remainingRouteTimeSeconds {
                parts.append(formatDurationMinutes(remTime))
            }
            if let remDist = snapshot.remainingRouteDistanceMeters {
                parts.append(formatDistance(remDist))
            }
            if let eta = snapshot.etaDate {
                parts.append("ETA \(formatETA(eta))")
            }
            return parts.isEmpty ? nil : parts.joined(separator: " • ")
        }()

        switch displayStyle {
        case .lengkap:
            let title = prefixTag.map { "\($0) • \(arrowToken) \(distText)" }
                ?? "\(arrowToken) \(distText) • \(maneuver.shortLabel)"
            var lines: [String] = []
            if arrowStyle == .bannerRow {
                lines.append("\(maneuver.bannerArrows)  ke \(road)")
            } else {
                lines.append("ke \(road)")
            }
            if let remDist = snapshot.remainingRouteDistanceMeters,
               let remTime = snapshot.remainingRouteTimeSeconds {
                var footer = "Sisa \(formatDistance(remDist)), \(formatDurationMinutes(remTime))"
                if let eta = snapshot.etaDate {
                    footer += " • ETA \(formatETA(eta))"
                }
                lines.append(footer)
            } else if let eta = snapshot.etaDate {
                lines.append("ETA \(formatETA(eta))")
            }
            return BandNotificationPayload(
                title: title,
                body: lines.joined(separator: "\n"),
                maneuver: maneuver,
                isReroute: isReroute
            )

        case .duaBelokan:
            let title = prefixTag.map { "\($0) • \(arrowToken) \(distText)" }
                ?? "\(arrowToken) \(distText) • \(road)"
            var lines: [String] = []
            if arrowStyle == .bannerRow {
                lines.append("\(maneuver.bannerArrows)  \(maneuver.shortLabel)")
            } else {
                lines.append(maneuver.shortLabel)
            }
            if let nextLine {
                lines.append(nextLine)
            }
            return BandNotificationPayload(
                title: title,
                body: lines.joined(separator: "\n"),
                maneuver: maneuver,
                isReroute: isReroute
            )

        case .peta:
            let title = prefixTag.map { "\($0) • \(arrowToken) \(distText)" }
                ?? "\(arrowToken) \(distText) • \(road)"
            var footerParts = [maneuver.shortLabel]
            if let remDist = snapshot.remainingRouteDistanceMeters {
                footerParts.append(formatDistance(remDist))
            }
            if let remTime = snapshot.remainingRouteTimeSeconds {
                footerParts.append(formatDurationMinutes(remTime))
            }
            let prefix = arrowStyle == .bannerRow ? "\(maneuver.bannerArrows)  " : ""
            return BandNotificationPayload(
                title: title,
                body: "\(prefix)\(footerParts.joined(separator: " • "))",
                maneuver: maneuver,
                isReroute: isReroute
            )

        case .dasbor:
            var metrics: [String] = []
            if let speed = snapshot.speedKmh, speed >= 0 {
                metrics.append("\(speed) km/j")
            }
            if let heading = snapshot.headingDegrees, heading >= 0 {
                let norm = ((heading % 360) + 360) % 360
                metrics.append("\(NavigationSnapshot.compassLabel(from: norm)) \(norm)°")
            }
            let titleCore = "\(arrowToken) \(distText)"
            let title: String
            if let prefixTag {
                title = "\(prefixTag) • \(titleCore)"
            } else if !metrics.isEmpty {
                title = "\(metrics.joined(separator: " • ")) • \(titleCore)"
            } else {
                title = "\(titleCore) • \(maneuver.shortLabel.uppercased())"
            }

            var lines: [String] = []
            if arrowStyle == .bannerRow {
                lines.append("\(maneuver.bannerArrows)  \(maneuver.shortLabel) • ke \(road)")
            } else {
                lines.append("\(maneuver.shortLabel) • ke \(road)")
            }
            if let nextLine {
                lines.append(nextLine)
            }
            if let summaryLine {
                lines.append(summaryLine)
            }
            return BandNotificationPayload(
                title: title,
                body: lines.joined(separator: "\n"),
                maneuver: maneuver,
                isReroute: isReroute
            )
        }
    }

    static func shouldSendNotification(for maneuver: ManeuverType, notifyRoundabouts: Bool) -> Bool {
        if maneuver.isRoundabout && !notifyRoundabouts {
            return false
        }
        return true
    }

    static func firstEligibleStepIndex(in steps: [ParsedStep], notifyRoundabouts: Bool) -> Int? {
        guard !steps.isEmpty else { return nil }
        if notifyRoundabouts { return 0 }
        return steps.firstIndex { !$0.maneuver.isRoundabout }
    }

    static func formatBody(
        maneuver: ManeuverType,
        distanceMeters: CLLocationDistance,
        roadName: String?,
        style: ArrowStyle = .classic
    ) -> String {
        if maneuver == .arrive {
            if let cleanRoad = cleanRoadName(roadName) {
                return "Tujuan di \(cleanRoad)"
            }
            return "Anda telah sampai di tujuan"
        }

        let distanceText = formatDistance(distanceMeters)
        let actionPart = "\(maneuver.shortLabel) \(distanceText)"
        let cleanRoad = cleanRoadName(roadName)

        switch style {
        case .bannerRow:
            if let cleanRoad {
                return "\(maneuver.bannerArrows)  \(actionPart)\n\(cleanRoad)"
            }
            return "\(maneuver.bannerArrows)  \(actionPart)"
        case .doubleEmoji, .classic:
            if let cleanRoad {
                return "\(actionPart) • \(cleanRoad)"
            }
            return actionPart
        }
    }

    static func formatManeuver(
        step: ParsedStep,
        distanceMeters: CLLocationDistance,
        style: ArrowStyle = .classic
    ) -> BandNotificationPayload {
        if step.maneuver == .arrive {
            let title: String
            switch style {
            case .bannerRow: title = "🏁 TIBA DI TUJUAN"
            case .doubleEmoji: title = "🏁🏁 TIBA DI TUJUAN"
            case .classic: title = arrivalTitle
            }
            return BandNotificationPayload(
                title: title,
                body: formatBody(maneuver: .arrive, distanceMeters: 0, roadName: step.roadName, style: style),
                maneuver: .arrive
            )
        }

        let title: String
        switch style {
        case .bannerRow:
            title = "\(step.maneuver.emoji) \(step.maneuver.shortLabel.uppercased())"
        case .doubleEmoji:
            title = "\(step.maneuver.doubleEmoji) \(step.maneuver.shortLabel.uppercased())"
        case .classic:
            title = "\(step.maneuver.emoji) \(step.maneuver.shortLabel)"
        }

        return BandNotificationPayload(
            title: title,
            body: formatBody(
                maneuver: step.maneuver,
                distanceMeters: distanceMeters,
                roadName: step.roadName,
                style: style
            ),
            maneuver: step.maneuver
        )
    }

    static func formatReroute(
        nextStep: ParsedStep,
        distanceMeters: CLLocationDistance,
        style: ArrowStyle = .classic
    ) -> BandNotificationPayload {
        let title: String
        switch style {
        case .bannerRow: title = "🔁 RUTE BERUBAH"
        case .doubleEmoji: title = "🔁🔁 RUTE BERUBAH"
        case .classic: title = rerouteTitle
        }

        return BandNotificationPayload(
            title: title,
            body: formatBody(
                maneuver: nextStep.maneuver,
                distanceMeters: distanceMeters,
                roadName: nextStep.roadName,
                style: style
            ),
            maneuver: nextStep.maneuver,
            isReroute: true
        )
    }

    static func formatRouteStart(
        firstStep: ParsedStep,
        distanceMeters: CLLocationDistance,
        style: ArrowStyle = .classic
    ) -> BandNotificationPayload {
        let title: String
        switch style {
        case .bannerRow: title = "🧭 NAVIGASI DIMULAI"
        case .doubleEmoji: title = "🧭 \(firstStep.maneuver.doubleEmoji) MULAI"
        case .classic: title = routeStartTitle
        }

        return BandNotificationPayload(
            title: title,
            body: formatBody(
                maneuver: firstStep.maneuver,
                distanceMeters: distanceMeters,
                roadName: firstStep.roadName,
                style: style
            ),
            maneuver: firstStep.maneuver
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
        if lower.contains("bundaran") || lower.contains("bunderan") || lower.contains("roundabout") || lower.contains("traffic circle") || lower.contains("rotary") {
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
        // Prefer destination prepositions (onto/menuju/ke) before location prepositions (on/di)
        // and use the last match so strings like "Di bunderan keluar ke-1 ke Jalan Pemuda" extract "Jalan Pemuda".
        let patterns = [
            #"(?i)\b(?:onto|into|toward|towards)\s+(.+)$"#,
            #"(?i)\b(?:menuju|ke arah|ke|melalui|lewat)\s+(.+)$"#,
            #"(?i)\b(?:on|via|di)\s+(.+)$"#
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(raw.startIndex..<raw.endIndex, in: raw)
            if let match = regex.matches(in: raw, options: [], range: range).last,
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
