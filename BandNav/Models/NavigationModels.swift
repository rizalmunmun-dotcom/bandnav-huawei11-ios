import Foundation
import CoreLocation

enum ManeuverType: Equatable, Hashable {
    case straight
    case turnLeft
    case turnRight
    case slightLeft
    case slightRight
    case sharpLeft
    case sharpRight
    case uTurn
    case roundabout(exit: Int?)
    case merge
    case ramp
    case arrive

    var emoji: String {
        switch self {
        case .straight: return "⬆️"
        case .turnLeft: return "⬅️"
        case .turnRight: return "➡️"
        case .slightLeft: return "↖️"
        case .slightRight: return "↗️"
        case .sharpLeft: return "↩️"
        case .sharpRight: return "↪️"
        case .uTurn: return "↩️"
        case .roundabout: return "🔄"
        case .merge: return "↗️"
        case .ramp: return "↘️"
        case .arrive: return "🏁"
        }
    }

    var shortLabel: String {
        switch self {
        case .straight: return "Lurus"
        case .turnLeft: return "Belok kiri"
        case .turnRight: return "Belok kanan"
        case .slightLeft: return "Agak ke kiri"
        case .slightRight: return "Agak ke kanan"
        case .sharpLeft: return "Belok tajam kiri"
        case .sharpRight: return "Belok tajam kanan"
        case .uTurn: return "Putar balik"
        case .roundabout(let exit):
            if let exit {
                return "Bundaran keluar \(exit)"
            }
            return "Bundaran"
        case .merge: return "Masuk jalur"
        case .ramp: return "Jalur keluar"
        case .arrive: return "Tiba di tujuan"
        }
    }
    var isRoundabout: Bool {
        if case .roundabout = self { return true }
        return false
    }

    var sfSymbolName: String {
        switch self {
        case .straight: return "arrow.up"
        case .turnLeft: return "arrow.turn.up.left"
        case .turnRight: return "arrow.turn.up.right"
        case .slightLeft: return "arrow.up.left"
        case .slightRight: return "arrow.up.right"
        case .sharpLeft: return "arrow.uturn.left"
        case .sharpRight: return "arrow.uturn.right"
        case .uTurn: return "arrow.uturn.down"
        case .roundabout: return "arrow.triangle.2.circlepath"
        case .merge: return "arrow.merge"
        case .ramp: return "arrow.down.right"
        case .arrive: return "flag.checkered"
        }
    }

    var bannerArrows: String {
        "\(emoji) \(emoji) \(emoji)"
    }

    var doubleEmoji: String {
        "\(emoji)\(emoji)"
    }
}

enum BandDisplayStyle: String, CaseIterable, Identifiable {
    case lengkap
    case duaBelokan
    case peta
    case dasbor

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lengkap: return "Lengkap"
        case .duaBelokan: return "Dua belokan"
        case .peta: return "Peta"
        case .dasbor: return "Dasbor"
        }
    }

    var description: String {
        switch self {
        case .lengkap:
            return "Jarak, panah belokan besar, nama jalan, progres, dan estimasi tiba dalam satu layar."
        case .duaBelokan:
            return "Menampilkan belokan sekarang, petunjuk lajur simpang, dan belokan berikutnya."
        case .peta:
            return "Pratinjau jalur gelap dengan ringkasan jarak, nama jalan, dan sisa perjalanan."
        case .dasbor:
            return "Laju, arah, belokan, lajur, dan sisa perjalanan dalam satu layar. Hurufnya lebih kecil dari gaya lain. Batas kecepatan dan lajur hanya muncul bila tercatat di peta. Contoh di atas memakai angka contoh."
        }
    }
}

struct NavigationSnapshot: Equatable {
    let currentStep: ParsedStep
    let distanceToTurnMeters: CLLocationDistance
    let nextStep: ParsedStep?
    let nextStepDistanceMeters: CLLocationDistance?
    let remainingRouteDistanceMeters: CLLocationDistance?
    let remainingRouteTimeSeconds: TimeInterval?
    let etaDate: Date?
    let speedKmh: Int?
    let headingDegrees: Int?
    let progress: Double?

    static var sample: NavigationSnapshot {
        NavigationSnapshot(
            currentStep: ParsedStep(
                maneuver: .turnRight,
                roadName: "Jalan Ir. H. Djuanda",
                rawInstruction: "Belok kanan ke Jalan Ir. H. Djuanda"
            ),
            distanceToTurnMeters: 150,
            nextStep: ParsedStep(
                maneuver: .turnLeft,
                roadName: "Jl. Diponegoro",
                rawInstruction: "Belok kiri ke Jl. Diponegoro"
            ),
            nextStepDistanceMeters: 80,
            remainingRouteDistanceMeters: 2000,
            remainingRouteTimeSeconds: 300,
            etaDate: Calendar.current.date(bySettingHour: 10, minute: 57, second: 0, of: Date()),
            speedKmh: 42,
            headingDegrees: 12,
            progress: 0.55
        )
    }

    static func compassLabel(from degrees: Int) -> String {
        let normalized = ((degrees % 360) + 360) % 360
        let labels = ["U", "TL", "T", "TG", "S", "BD", "B", "BL"]
        let index = Int((Double(normalized) + 22.5) / 45.0) % 8
        return labels[index]
    }
}

enum ArrowStyle: String, CaseIterable, Identifiable {
    case bannerRow
    case doubleEmoji
    case classic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bannerRow: return "Baris Panah Besar"
        case .doubleEmoji: return "Panah Ganda"
        case .classic: return "Klasik (Foto)"
        }
    }

    var description: String {
        switch self {
        case .bannerRow: return "3 panah besar di baris khusus + nama jalan terpisah"
        case .doubleEmoji: return "2 panah tebal + judul huruf kapital"
        case .classic: return "Tampilan ringkas persis seperti foto referensi"
        }
    }
}

struct ParsedStep: Equatable {
    let maneuver: ManeuverType
    let roadName: String?
    let rawInstruction: String
}

struct BandNotificationPayload: Equatable {
    let title: String
    let body: String
    let maneuver: ManeuverType?
    let isReroute: Bool

    init(title: String, body: String, maneuver: ManeuverType? = nil, isReroute: Bool = false) {
        self.title = title
        self.body = body
        self.maneuver = maneuver
        self.isReroute = isReroute
    }
}

struct NavigationLogEntry: Identifiable, Equatable {
    let id = UUID()
    let timestamp: Date
    let title: String
    let body: String
}

struct SavedDestination: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let subtitle: String
    let coordinate: CLLocationCoordinate2D

    static func == (lhs: SavedDestination, rhs: SavedDestination) -> Bool {
        lhs.id == rhs.id
    }
}
