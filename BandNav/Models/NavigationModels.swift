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
}

struct ParsedStep: Equatable {
    let maneuver: ManeuverType
    let roadName: String?
    let rawInstruction: String
}

struct BandNotificationPayload: Equatable {
    let title: String
    let body: String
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
