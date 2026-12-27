import SwiftUI

struct BandScreenMiniPreview: View {
    let style: BandDisplayStyle
    let snapshot: NavigationSnapshot
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.black)

                screenContent
                    .padding(10)
            }
            .frame(width: 142, height: 196)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        isSelected ? Color(red: 0.04, green: 0.52, blue: 1.0) : Color(white: 0.32),
                        lineWidth: isSelected ? 4 : 3
                    )
            )
            .shadow(
                color: isSelected ? Color(red: 0.04, green: 0.52, blue: 1.0).opacity(0.32) : .clear,
                radius: 8,
                y: 2
            )

            Text(style.displayName)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundColor(isSelected ? Color(red: 0.16, green: 0.60, blue: 1.0) : .white)
        }
    }

    @ViewBuilder
    private var screenContent: some View {
        switch style {
        case .lengkap:
            lengkapContent
        case .duaBelokan:
            duaBelokanContent
        case .peta:
            petaContent
        case .dasbor:
            dasborContent
        }
    }

    private var currentRoad: String {
        snapshot.currentStep.roadName ?? "Jalan Ir. H. Djuanda"
    }

    private var shortRoad: String {
        currentRoad
            .replacingOccurrences(of: "Jalan ", with: "Jl. ")
    }

    private var distText: String {
        BandNotificationFormatter.formatDistance(snapshot.distanceToTurnMeters)
    }

    private var remainingDistText: String {
        snapshot.remainingRouteDistanceMeters.map(BandNotificationFormatter.formatDistance) ?? "2.0 km"
    }

    private var remainingTimeText: String {
        snapshot.remainingRouteTimeSeconds.map(BandNotificationFormatter.formatDurationMinutes) ?? "5 mnt"
    }

    private var etaText: String {
        snapshot.etaDate.map(BandNotificationFormatter.formatETA) ?? "10:57"
    }

    private var timeNowText: String {
        BandNotificationFormatter.formatETA(Date())
    }

    private var bandBlue: Color {
        Color(red: 0.23, green: 0.57, blue: 1.0)
    }

    // 1. Lengkap
    private var lengkapContent: some View {
        VStack(spacing: 6) {
            HStack {
                Text("BLE")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(bandBlue)
                Spacer()
                Text(timeNowText)
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.8))
            }

            Text(distText)
                .font(.system(size: 23, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Image(systemName: snapshot.currentStep.maneuver.sfSymbolName)
                .font(.system(size: 30, weight: .bold))
                .foregroundColor(bandBlue)
                .padding(.vertical, 2)

            VStack(spacing: 1) {
                Text(snapshot.currentStep.maneuver.shortLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                Text("ke \(currentRoad)")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundColor(bandBlue.opacity(0.95))
                    .lineLimit(1)
            }

            Spacer(minLength: 2)

            progressBar

            VStack(spacing: 1) {
                Text("Sisa \(remainingDistText), \(remainingTimeText)")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
                Text("ETA \(etaText)")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 7))
        }
    }

    // 2. Dua belokan
    private var duaBelokanContent: some View {
        VStack(spacing: 6) {
            Image(systemName: snapshot.currentStep.maneuver.sfSymbolName)
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(bandBlue)
                .padding(.top, 2)

            Text(distText)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text(shortRoad)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(bandBlue)
                .lineLimit(1)

            // Lane guidance card mirroring the screenshot
            VStack(spacing: 4) {
                Text("Di simpang ini: kanan")
                    .font(.system(size: 7.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))

                HStack(spacing: 6) {
                    laneCell(symbol: "arrow.turn.up.left", highlighted: false)
                    laneCell(symbol: "arrow.up", highlighted: false)
                    laneCell(symbol: "arrow.turn.up.right", highlighted: true)
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))

            Spacer(minLength: 0)

            HStack(spacing: 4) {
                Text("Lalu")
                    .foregroundColor(.white.opacity(0.75))
                Image(systemName: (snapshot.nextStep?.maneuver ?? .turnLeft).sfSymbolName)
                    .foregroundColor(bandBlue)
                Text(snapshot.nextStepDistanceMeters.map(BandNotificationFormatter.formatDistance) ?? "80 m")
                    .fontWeight(.bold)
                    .foregroundColor(.white)
            }
            .font(.system(size: 9.5))
        }
    }

    private func laneCell(symbol: String, highlighted: Bool) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(highlighted ? .white : .white.opacity(0.45))
            if highlighted {
                Text("AMBIL")
                    .font(.system(size: 6, weight: .heavy))
                    .foregroundColor(.white)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 30)
        .background(
            highlighted ? bandBlue : Color.clear,
            in: RoundedRectangle(cornerRadius: 6)
        )
    }

    // 3. Peta
    private var petaContent: some View {
        VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 0.11, green: 0.13, blue: 0.17))

                // Stylized dark road grid matching screenshot
                Canvas { context, size in
                    var road = Path()
                    road.move(to: CGPoint(x: 0, y: size.height * 0.25))
                    road.addLine(to: CGPoint(x: size.width, y: size.height * 0.42))
                    road.move(to: CGPoint(x: size.width * 0.15, y: 0))
                    road.addLine(to: CGPoint(x: size.width * 0.35, y: size.height))
                    road.move(to: CGPoint(x: size.width * 0.80, y: 0))
                    road.addLine(to: CGPoint(x: size.width * 0.65, y: size.height))
                    road.move(to: CGPoint(x: 0, y: size.height * 0.72))
                    road.addLine(to: CGPoint(x: size.width, y: size.height * 0.58))
                    context.stroke(road, with: .color(.white.opacity(0.22)), lineWidth: 5)

                    var route = Path()
                    route.move(to: CGPoint(x: size.width * 0.48, y: size.height * 0.96))
                    route.addLine(to: CGPoint(x: size.width * 0.48, y: size.height * 0.36))
                    route.addLine(to: CGPoint(x: size.width * 0.96, y: size.height * 0.32))
                    context.stroke(route, with: .color(bandBlue), style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round))
                }

                VStack {
                    Text(timeNowText)
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.65), in: Capsule())
                        .padding(.top, 5)
                    Spacer()
                }

                Circle()
                    .fill(Color.white)
                    .frame(width: 18, height: 18)
                    .overlay(
                        Image(systemName: "location.north.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(bandBlue)
                    )
                    .offset(y: 8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(spacing: 1) {
                HStack(spacing: 4) {
                    Image(systemName: snapshot.currentStep.maneuver.sfSymbolName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(bandBlue)
                    Text(distText)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                }
                Text(shortRoad)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(bandBlue)
                    .lineLimit(1)
                Text("\(remainingDistText), \(remainingTimeText)")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(.white.opacity(0.78))
            }
        }
    }

    // 4. Dasbor
    private var dasborContent: some View {
        VStack(alignment: .leading, spacing: 5) {
            // Top bar
            HStack(spacing: 3) {
                Text(timeNowText)
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
                Text("BandNav")
                    .foregroundColor(.white.opacity(0.75))
                Spacer()
                Text("BLE")
                    .foregroundColor(bandBlue)
            }
            .font(.system(size: 7.5, weight: .semibold, design: .rounded))

            // Speed limit + live speed + compass
            HStack(spacing: 5) {
                Text("50")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(.black)
                    .frame(width: 17, height: 17)
                    .background(Color.white, in: Circle())
                    .overlay(Circle().stroke(Color.red, lineWidth: 2))

                HStack(alignment: .lastTextBaseline, spacing: 1) {
                    Text("\(snapshot.speedKmh ?? 42)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text("km/j")
                        .font(.system(size: 7))
                        .foregroundColor(.white.opacity(0.7))
                }

                Spacer()

                let heading = snapshot.headingDegrees ?? 12
                Text("\(NavigationSnapshot.compassLabel(from: heading)) \(heading)°")
                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
            }

            // Big arrow + distance
            HStack(spacing: 6) {
                Image(systemName: snapshot.currentStep.maneuver.sfSymbolName)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(bandBlue)
                Text(distText)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.65)
                    .lineLimit(1)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(snapshot.currentStep.maneuver.shortLabel)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white)
                Text("ke \(currentRoad)")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(bandBlue)
                    .lineLimit(1)
            }

            // Compact lane guidance row
            HStack(spacing: 4) {
                Image(systemName: "arrow.turn.up.left")
                    .foregroundColor(.white.opacity(0.5))
                Image(systemName: "arrow.up")
                    .foregroundColor(.white.opacity(0.5))
                Image(systemName: "arrow.turn.up.right")
                    .foregroundColor(.white)
                    .padding(2)
                    .background(bandBlue, in: RoundedRectangle(cornerRadius: 3))
                Text("Lajur kanan")
                    .foregroundColor(.white.opacity(0.88))
                    .lineLimit(1)
            }
            .font(.system(size: 7.5, weight: .semibold))

            // Next turn preview
            if let next = snapshot.nextStep {
                HStack(spacing: 3) {
                    Image(systemName: next.maneuver.sfSymbolName)
                        .foregroundColor(bandBlue)
                    Text("Lalu \(snapshot.nextStepDistanceMeters.map(BandNotificationFormatter.formatDistance) ?? "80 m"): \(next.maneuver.shortLabel.lowercased())")
                        .foregroundColor(.white.opacity(0.88))
                        .lineLimit(1)
                }
                .font(.system(size: 7.5))
            }

            progressBar

            // Remaining metrics card
            VStack(spacing: 2) {
                HStack(spacing: 6) {
                    Label(remainingTimeText, systemImage: "clock")
                    Label(remainingDistText, systemImage: "ruler")
                }
                .font(.system(size: 7.2, weight: .semibold))
                .foregroundColor(.white)

                Text("ETA \(etaText) • 2x pendek")
                    .font(.system(size: 6.8, weight: .medium))
                    .foregroundColor(Color(red: 0.30, green: 0.85, blue: 0.55))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 6))
        }
    }

    private var progressBar: some View {
        GeometryReader { geo in
            let progress = max(0.08, min(1.0, snapshot.progress ?? 0.55))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.20))
                Capsule()
                    .fill(bandBlue)
                    .frame(width: geo.size.width * progress)
            }
        }
        .frame(height: 3.5)
    }
}
