import Foundation
import MapKit
import CoreLocation
import Combine

@MainActor
final class NavigationEngine: NSObject, ObservableObject {
    @Published var userLocation: CLLocation?
    @Published var locationAuthStatus: CLAuthorizationStatus = .notDetermined
    @Published var notificationGranted: Bool = false

    @Published var destination: SavedDestination?
    @Published var activeRoute: MKRoute?
    @Published var isNavigating: Bool = false
    @Published var currentStepIndex: Int = 0
    @Published var distanceToNextManeuver: CLLocationDistance = 0
    @Published var currentPayload: BandNotificationPayload?
    @Published var currentManeuver: ManeuverType = .straight
    @Published var currentIsReroute: Bool = false
    @Published var activeSnapshot: NavigationSnapshot = .sample
    @Published var currentSpeedKmh: Int?
    @Published var currentHeadingDegrees: Int?
    @Published var statusMessage: String = "Siap digunakan"
    @Published var logs: [NavigationLogEntry] = []

    // User preferences persisted in UserDefaults
    @Published var displayStyle: BandDisplayStyle {
        didSet { UserDefaults.standard.set(displayStyle.rawValue, forKey: Keys.displayStyle) }
    }
    @Published var notificationsMuted: Bool {
        didSet { UserDefaults.standard.set(notificationsMuted, forKey: Keys.notificationsMuted) }
    }
    @Published var vibrateBeforeTurn: Bool {
        didSet { UserDefaults.standard.set(vibrateBeforeTurn, forKey: Keys.vibrateBeforeTurn) }
    }
    @Published var arrowStyle: ArrowStyle {
        didSet { UserDefaults.standard.set(arrowStyle.rawValue, forKey: Keys.arrowStyle) }
    }
    @Published var notifyRoundabouts: Bool {
        didSet { UserDefaults.standard.set(notifyRoundabouts, forKey: Keys.notifyRoundabouts) }
    }
    @Published var offRouteThresholdMeters: Double {
        didSet { UserDefaults.standard.set(offRouteThresholdMeters, forKey: Keys.offRouteThreshold) }
    }
    @Published var keepOnlyLatestNotification: Bool {
        didSet { UserDefaults.standard.set(keepOnlyLatestNotification, forKey: Keys.keepOnlyLatest) }
    }
    @Published var notifyAt1000m: Bool {
        didSet { UserDefaults.standard.set(notifyAt1000m, forKey: Keys.notify1000m) }
    }
    @Published var notifyAt500m: Bool {
        didSet { UserDefaults.standard.set(notifyAt500m, forKey: Keys.notify500m) }
    }
    @Published var notifyAt200m: Bool {
        didSet { UserDefaults.standard.set(notifyAt200m, forKey: Keys.notify200m) }
    }
    @Published var notifyAt50m: Bool {
        didSet { UserDefaults.standard.set(notifyAt50m, forKey: Keys.notify50m) }
    }

    private enum Keys {
        static let displayStyle = "bandnav.displayStyle"
        static let notificationsMuted = "bandnav.notificationsMuted"
        static let vibrateBeforeTurn = "bandnav.vibrateBeforeTurn"
        static let arrowStyle = "bandnav.arrowStyle"
        static let notifyRoundabouts = "bandnav.notifyRoundabouts"
        static let offRouteThreshold = "bandnav.offRouteThreshold"
        static let keepOnlyLatest = "bandnav.keepOnlyLatest"
        static let notify1000m = "bandnav.notify1000m"
        static let notify500m = "bandnav.notify500m"
        static let notify200m = "bandnav.notify200m"
        static let notify50m = "bandnav.notify50m"
    }

    private let locationManager = CLLocationManager()
    private let notificationService = BandNotificationService.shared

    private var routePolylineCoords: [CLLocationCoordinate2D] = []
    private var stepPolylineCoords: [[CLLocationCoordinate2D]] = []
    private var stepDistances: [CLLocationDistance] = []
    private var parsedSteps: [ParsedStep] = []
    private var firedThresholds: Set<Int> = []
    private var consecutiveOffRouteCount = 0
    private var lastRerouteDate: Date = .distantPast
    private var isRerouting = false
    private var simulationTask: Task<Void, Never>?

    override init() {
        let defaults = UserDefaults.standard
        let storedDisplay = defaults.string(forKey: Keys.displayStyle).flatMap(BandDisplayStyle.init(rawValue:))
        self.displayStyle = storedDisplay ?? .dasbor
        self.notificationsMuted = defaults.object(forKey: Keys.notificationsMuted) as? Bool ?? false
        self.vibrateBeforeTurn = defaults.object(forKey: Keys.vibrateBeforeTurn) as? Bool ?? true
        let storedStyle = defaults.string(forKey: Keys.arrowStyle).flatMap(ArrowStyle.init(rawValue:))
        self.arrowStyle = storedStyle ?? .bannerRow
        self.notifyRoundabouts = defaults.object(forKey: Keys.notifyRoundabouts) as? Bool ?? true
        let storedThreshold = defaults.double(forKey: Keys.offRouteThreshold)
        self.offRouteThresholdMeters = storedThreshold > 0 ? storedThreshold : 45
        self.keepOnlyLatestNotification = defaults.object(forKey: Keys.keepOnlyLatest) as? Bool ?? true
        self.notifyAt1000m = defaults.object(forKey: Keys.notify1000m) as? Bool ?? true
        self.notifyAt500m = defaults.object(forKey: Keys.notify500m) as? Bool ?? true
        self.notifyAt200m = defaults.object(forKey: Keys.notify200m) as? Bool ?? true
        self.notifyAt50m = defaults.object(forKey: Keys.notify50m) as? Bool ?? true

        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = 5
        locationManager.activityType = .automotiveNavigation
        locationManager.pausesLocationUpdatesAutomatically = false
        locationAuthStatus = locationManager.authorizationStatus
    }

    var activeThresholds: [Int] {
        var values: [Int] = []
        if notifyAt1000m { values.append(1000) }
        if notifyAt500m { values.append(500) }
        if notifyAt200m { values.append(200) }
        if notifyAt50m { values.append(50) }
        return values.sorted(by: >)
    }

    func refreshPermissions() async {
        let status = await notificationService.currentAuthorizationStatus()
        notificationGranted = (status == .authorized || status == .provisional || status == .ephemeral)
        locationAuthStatus = locationManager.authorizationStatus
    }

    func requestAllPermissions() async {
        notificationGranted = await notificationService.requestPermission()
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if locationManager.authorizationStatus == .authorizedWhenInUse {
            locationManager.requestAlwaysAuthorization()
        }
        locationManager.startUpdatingLocation()
    }

    func requestAlwaysLocation() {
        locationManager.requestAlwaysAuthorization()
    }

    func startLocationUpdates() {
        locationManager.startUpdatingLocation()
    }

    func handleIncomingURL(_ url: URL) async {
        statusMessage = "Membaca tautan tujuan..."

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let queryItems = components?.queryItems ?? []
        let fallbackName = queryItems.first { $0.name.lowercased() == "name" }?.value

        // Handle bandnav://navigate?url=<shared-google-or-apple-maps-url>
        let rawTarget: String
        if let nestedURL = queryItems.first(where: { $0.name.lowercased() == "url" })?.value {
            rawTarget = nestedURL
        } else {
            rawTarget = url.absoluteString
        }

        guard let parsed = await MapsURLParser.resolveAndParse(rawTarget) else {
            statusMessage = "Tautan peta tidak dikenali"
            return
        }
        let dest = SavedDestination(
            name: parsed.label ?? fallbackName ?? "Tujuan dari Tautan",
            subtitle: String(format: "%.5f, %.5f", parsed.coordinate.latitude, parsed.coordinate.longitude),
            coordinate: parsed.coordinate
        )
        await startNavigation(to: dest)
    }

    func startNavigation(to target: SavedDestination) async {
        destination = target
        statusMessage = "Menghitung rute..."
        stopSimulation()

        // Enable background GPS only while actively navigating
        if locationAuthStatus == .authorizedAlways || locationAuthStatus == .authorizedWhenInUse {
            locationManager.allowsBackgroundLocationUpdates = true
            locationManager.showsBackgroundLocationIndicator = true
            locationManager.startUpdatingLocation()
        }

        let calculated = await calculateRoute(to: target.coordinate)
        guard let route = calculated else {
            statusMessage = "Gagal menemukan rute ke tujuan"
            return
        }

        applyRoute(route, isReroute: false)
        isNavigating = true
    }

    func stopNavigation() {
        stopSimulation()
        isNavigating = false
        activeRoute = nil
        routePolylineCoords = []
        stepPolylineCoords = []
        stepDistances = []
        parsedSteps = []
        activeSnapshot = .sample
        firedThresholds.removeAll()
        consecutiveOffRouteCount = 0
        currentStepIndex = 0
        distanceToNextManeuver = 0
        locationManager.allowsBackgroundLocationUpdates = false
        locationManager.showsBackgroundLocationIndicator = false
        statusMessage = "Navigasi dihentikan"
    }

    func previewSamplePayload() -> BandNotificationPayload {
        BandNotificationFormatter.formatDisplayStyle(
            .sample,
            displayStyle: displayStyle,
            arrowStyle: arrowStyle
        )
    }

    func sendStyleTestNotification(delaySeconds: TimeInterval = 3) {
        let payload = previewSamplePayload()
        dispatch(payload: payload, delaySeconds: delaySeconds, forceSound: true)
        if notificationsMuted {
            statusMessage = "Notifikasi sedang dimatikan (aktifkan toggle 'Matikan notifikasi' → off)"
        } else {
            statusMessage = delaySeconds > 0
                ? "Uji gaya \(displayStyle.displayName) dikirim dalam \(Int(delaySeconds)) dtk — kunci layar iPhone!"
                : "Uji gaya \(displayStyle.displayName) terkirim ke Band!"
        }
    }

    func sendExactPhotoTestNotification(delaySeconds: TimeInterval = 3) {
        let sample = ParsedStep(
            maneuver: .straight,
            roadName: "Jalan Raya Tonjong",
            rawInstruction: "Lurus ke Jalan Raya Tonjong"
        )
        let payload = BandNotificationFormatter.formatReroute(
            nextStep: sample,
            distanceMeters: 1600,
            style: arrowStyle
        )
        dispatch(payload: payload, delaySeconds: delaySeconds, forceSound: true)
        statusMessage = delaySeconds > 0
            ? "Notif uji dikirim dalam \(Int(delaySeconds)) dtk — kunci layar iPhone!"
            : "Notif uji terkirim ke Band!"
    }

    func runDemoSimulation() {
        stopSimulation()
        statusMessage = "Simulasi berjalan (cek Huawei Band 11)..."
        let style = arrowStyle
        let includeRoundabouts = notifyRoundabouts
        simulationTask = Task { [weak self] in
            guard let self else { return }

            let steps: [(ParsedStep, CLLocationDistance, Bool)] = [
                (ParsedStep(maneuver: .straight, roadName: "Jalan Raya Tonjong", rawInstruction: ""), 1600, false),
                (ParsedStep(maneuver: .straight, roadName: "Jalan Raya Tonjong", rawInstruction: ""), 1600, true),
                (ParsedStep(maneuver: .roundabout(exit: 2), roadName: "Jl. Sudirman", rawInstruction: ""), 150, false),
                (ParsedStep(maneuver: .turnRight, roadName: "Jalan Pemuda", rawInstruction: ""), 200, false),
                (ParsedStep(maneuver: .turnRight, roadName: "Jalan Pemuda", rawInstruction: ""), 15, false),
                (ParsedStep(maneuver: .arrive, roadName: "Jalan Pemuda", rawInstruction: ""), 0, false)
            ]

            var sequence: [BandNotificationPayload] = []
            for (idx, item) in steps.enumerated() {
                if !BandNotificationFormatter.shouldSendNotification(
                    for: item.0.maneuver,
                    notifyRoundabouts: includeRoundabouts
                ) {
                    continue
                }
                if idx == 0 {
                    sequence.append(BandNotificationFormatter.formatRouteStart(
                        firstStep: item.0,
                        distanceMeters: item.1,
                        style: style
                    ))
                } else if item.2 {
                    sequence.append(BandNotificationFormatter.formatReroute(
                        nextStep: item.0,
                        distanceMeters: item.1,
                        style: style
                    ))
                } else {
                    sequence.append(BandNotificationFormatter.formatManeuver(
                        step: item.0,
                        distanceMeters: item.1,
                        style: style
                    ))
                }
            }

            for (index, item) in sequence.enumerated() {
                if Task.isCancelled { return }
                self.dispatch(payload: item)
                if index < sequence.count - 1 {
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                }
            }
            if !Task.isCancelled {
                self.statusMessage = includeRoundabouts
                    ? "Simulasi selesai"
                    : "Simulasi selesai (bundaran dilewati)"
            }
        }
    }

    func stopSimulation() {
        simulationTask?.cancel()
        simulationTask = nil
    }

    func clearLogs() {
        logs.removeAll()
        notificationService.clearDelivered()
    }

    // MARK: - Routing

    private func calculateRoute(to coordinate: CLLocationCoordinate2D) async -> MKRoute? {
        let request = MKDirections.Request()
        if let userLocation {
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: userLocation.coordinate))
        } else {
            request.source = MKMapItem.forCurrentLocation()
        }
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        request.transportType = .automobile
        request.requestsAlternateRoutes = false

        do {
            let response = try await MKDirections(request: request).calculate()
            return response.routes.first
        } catch {
            return nil
        }
    }

    private func applyRoute(_ route: MKRoute, isReroute: Bool) {
        activeRoute = route
        routePolylineCoords = RouteGeometry.coordinates(from: route.polyline)

        // Filter out empty start-step instructions MapKit sometimes injects at index 0.
        let validSteps = route.steps.filter { !$0.instructions.trimmingCharacters(in: .whitespaces).isEmpty }
        let usableSteps = validSteps.isEmpty ? route.steps : validSteps

        stepPolylineCoords = usableSteps.map { RouteGeometry.coordinates(from: $0.polyline) }
        stepDistances = usableSteps.map { $0.distance }
        parsedSteps = usableSteps.map { BandNotificationFormatter.parseInstruction($0.instructions) }
        currentStepIndex = 0
        firedThresholds.removeAll()
        consecutiveOffRouteCount = 0

        guard !parsedSteps.isEmpty else { return }
        let firstDistance = usableSteps.first?.distance ?? 0
        distanceToNextManeuver = firstDistance

        // Pre-mark thresholds already passed at start so we don't fire a duplicate alert immediately.
        for threshold in activeThresholds where firstDistance <= Double(threshold) + 25 {
            firedThresholds.insert(threshold)
        }

        if let eligibleIndex = BandNotificationFormatter.firstEligibleStepIndex(
            in: parsedSteps,
            notifyRoundabouts: notifyRoundabouts
        ) {
            let accumulatedDistance = usableSteps.prefix(eligibleIndex + 1).reduce(0.0) { $0 + $1.distance }
            let snapshot = buildSnapshot(stepIndex: eligibleIndex, distanceToTurn: accumulatedDistance, route: route)
            activeSnapshot = snapshot
            let payload = BandNotificationFormatter.formatDisplayStyle(
                snapshot,
                displayStyle: displayStyle,
                arrowStyle: arrowStyle,
                isReroute: isReroute,
                isStart: !isReroute
            )
            dispatch(payload: payload, forceSound: true)
        } else if isReroute {
            // Every step is a roundabout while suppressed; still confirm the route changed.
            let title = arrowStyle == .classic ? BandNotificationFormatter.rerouteTitle : "🔁 RUTE BERUBAH"
            dispatch(payload: BandNotificationPayload(
                title: title,
                body: "Lanjutkan sesuai peta",
                maneuver: .straight,
                isReroute: true
            ), forceSound: true)
        }
        statusMessage = isReroute ? "Rute diperbarui" : "Navigasi aktif"
    }

    private func buildSnapshot(
        stepIndex: Int,
        distanceToTurn: CLLocationDistance,
        route: MKRoute? = nil
    ) -> NavigationSnapshot {
        let clampedIndex = min(max(0, stepIndex), max(0, parsedSteps.count - 1))
        let currentStep = parsedSteps[clampedIndex]

        // Pick next visible step (skipping roundabout steps when disabled)
        var nextIndex: Int?
        var scanIndex = clampedIndex + 1
        while scanIndex < parsedSteps.count {
            if BandNotificationFormatter.shouldSendNotification(
                for: parsedSteps[scanIndex].maneuver,
                notifyRoundabouts: notifyRoundabouts
            ) {
                nextIndex = scanIndex
                break
            }
            scanIndex += 1
        }
        let nextStep = nextIndex.map { parsedSteps[$0] }
        let nextDistance = nextIndex.map { idx in
            (clampedIndex + 1...idx).reduce(0.0) { sum, i in
                sum + (i < stepDistances.count ? stepDistances[i] : 0)
            }
        }

        let tailDistance = stepDistances.dropFirst(clampedIndex + 1).reduce(0.0, +)
        let remainingDist = max(0, distanceToTurn + tailDistance)
        let activeOrPassedRoute = route ?? activeRoute
        let totalDistance = max(1, activeOrPassedRoute?.distance ?? remainingDist)
        let progress = max(0, min(1, 1.0 - (remainingDist / totalDistance)))

        let remainingTime: TimeInterval? = activeOrPassedRoute.map { r in
            max(60, r.expectedTravelTime * (remainingDist / totalDistance))
        }
        let eta = remainingTime.map { Date().addingTimeInterval($0) }

        return NavigationSnapshot(
            currentStep: currentStep,
            distanceToTurnMeters: distanceToTurn,
            nextStep: nextStep,
            nextStepDistanceMeters: nextDistance,
            remainingRouteDistanceMeters: remainingDist,
            remainingRouteTimeSeconds: remainingTime,
            etaDate: eta,
            speedKmh: currentSpeedKmh,
            headingDegrees: currentHeadingDegrees,
            progress: progress
        )
    }

    private func handleLocationUpdate(_ location: CLLocation) {
        userLocation = location
        if location.speed >= 0 {
            currentSpeedKmh = Int((location.speed * 3.6).rounded())
        }
        if location.course >= 0 {
            currentHeadingDegrees = Int(location.course.rounded()) % 360
        }
        guard isNavigating, !parsedSteps.isEmpty, let dest = destination else { return }

        // Ignore wildly inaccurate GPS jumps
        guard location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 65 else { return }

        // 1. Arrival check
        let distToDest = RouteGeometry.distance(location.coordinate, dest.coordinate)
        if distToDest <= 30 {
            let arrivalStep = ParsedStep(maneuver: .arrive, roadName: dest.name, rawInstruction: "")
            let arrival = BandNotificationFormatter.formatManeuver(
                step: arrivalStep,
                distanceMeters: 0,
                style: arrowStyle
            )
            dispatch(payload: arrival)
            stopNavigation()
            statusMessage = "Tiba di \(dest.name)"
            return
        }

        // 2. Off-route detection -> reroute notification ("🔁 Rute berubah")
        let offRouteDist = RouteGeometry.distanceToPolyline(
            from: location.coordinate,
            polylineCoords: routePolylineCoords
        )
        if offRouteDist > offRouteThresholdMeters {
            consecutiveOffRouteCount += 1
            if consecutiveOffRouteCount >= 2,
               !isRerouting,
               Date().timeIntervalSince(lastRerouteDate) >= 12 {
                triggerReroute(to: dest.coordinate)
                return
            }
        } else {
            consecutiveOffRouteCount = 0
        }

        // 3. Step progression: advance when closer to the next step than the end of the current one
        while currentStepIndex + 1 < stepPolylineCoords.count {
            let distToCurrent = RouteGeometry.distanceToPolyline(
                from: location.coordinate,
                polylineCoords: stepPolylineCoords[currentStepIndex]
            )
            let distToNext = RouteGeometry.distanceToPolyline(
                from: location.coordinate,
                polylineCoords: stepPolylineCoords[currentStepIndex + 1]
            )
            if distToNext + 8 < distToCurrent && distToNext < 40 {
                currentStepIndex += 1
                firedThresholds.removeAll()
                let step = parsedSteps[currentStepIndex]
                let stepDist = RouteGeometry.remainingDistanceAlongPolyline(
                    from: location.coordinate,
                    polylineCoords: stepPolylineCoords[currentStepIndex]
                )
                distanceToNextManeuver = stepDist
                if BandNotificationFormatter.shouldSendNotification(
                    for: step.maneuver,
                    notifyRoundabouts: notifyRoundabouts
                ) {
                    let snapshot = buildSnapshot(stepIndex: currentStepIndex, distanceToTurn: stepDist)
                    activeSnapshot = snapshot
                    let payload = BandNotificationFormatter.formatDisplayStyle(
                        snapshot,
                        displayStyle: displayStyle,
                        arrowStyle: arrowStyle
                    )
                    dispatch(payload: payload, forceSound: stepDist <= 30)
                }
            } else {
                break
            }
        }

        // 4. Distance milestone check for the current step
        let remaining = RouteGeometry.remainingDistanceAlongPolyline(
            from: location.coordinate,
            polylineCoords: stepPolylineCoords[currentStepIndex]
        )
        distanceToNextManeuver = remaining
        activeSnapshot = buildSnapshot(stepIndex: currentStepIndex, distanceToTurn: remaining)

        let step = parsedSteps[currentStepIndex]
        // Find the smallest threshold crossed so fast speeds never skip an alert,
        // and mark all larger thresholds fired to avoid duplicate buzzes.
        let crossed = activeThresholds.filter { !firedThresholds.contains($0) && remaining <= Double($0) }
        if let targetThreshold = crossed.min() {
            for t in crossed {
                firedThresholds.insert(t)
            }
            if BandNotificationFormatter.shouldSendNotification(
                for: step.maneuver,
                notifyRoundabouts: notifyRoundabouts
            ) {
                let payload = BandNotificationFormatter.formatDisplayStyle(
                    activeSnapshot,
                    displayStyle: displayStyle,
                    arrowStyle: arrowStyle
                )
                dispatch(payload: payload, forceSound: targetThreshold <= 50 || vibrateBeforeTurn)
            }
        }
    }

    private func triggerReroute(to coordinate: CLLocationCoordinate2D) {
        isRerouting = true
        lastRerouteDate = Date()
        statusMessage = "Keluar jalur, menghitung ulang..."

        Task { [weak self] in
            guard let self else { return }
            defer { self.isRerouting = false }
            if let newRoute = await self.calculateRoute(to: coordinate), self.isNavigating {
                self.applyRoute(newRoute, isReroute: true)
            }
        }
    }

    private func dispatch(payload: BandNotificationPayload, delaySeconds: TimeInterval = 0, forceSound: Bool = false) {
        currentPayload = payload
        if let maneuver = payload.maneuver {
            currentManeuver = maneuver
        }
        currentIsReroute = payload.isReroute
        let entry = NavigationLogEntry(timestamp: Date(), title: payload.title, body: payload.body)
        logs.insert(entry, at: 0)
        if logs.count > 40 {
            logs.removeLast()
        }
        guard !notificationsMuted else { return }
        notificationService.send(
            payload: payload,
            replacePrevious: false,
            keepOnlyLatestInCenter: keepOnlyLatestNotification,
            playSound: forceSound || vibrateBeforeTurn,
            delaySeconds: delaySeconds
        )
    }
}

extension NavigationEngine: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.locationAuthStatus = manager.authorizationStatus
            if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
                manager.startUpdatingLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            self.handleLocationUpdate(latest)
        }
    }
}
