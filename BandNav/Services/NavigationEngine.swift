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
    @Published var statusMessage: String = "Siap digunakan"
    @Published var logs: [NavigationLogEntry] = []

    // User preferences persisted in UserDefaults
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
    private var parsedSteps: [ParsedStep] = []
    private var firedThresholds: Set<Int> = []
    private var consecutiveOffRouteCount = 0
    private var lastRerouteDate: Date = .distantPast
    private var isRerouting = false
    private var simulationTask: Task<Void, Never>?

    override init() {
        let defaults = UserDefaults.standard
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
        parsedSteps = []
        firedThresholds.removeAll()
        consecutiveOffRouteCount = 0
        currentStepIndex = 0
        distanceToNextManeuver = 0
        locationManager.allowsBackgroundLocationUpdates = false
        locationManager.showsBackgroundLocationIndicator = false
        statusMessage = "Navigasi dihentikan"
    }

    func sendExactPhotoTestNotification(delaySeconds: TimeInterval = 3) {
        let payload = BandNotificationPayload(
            title: BandNotificationFormatter.rerouteTitle,
            body: "Lurus 1.6 km • Jalan Raya Tonjong"
        )
        dispatch(payload: payload, delaySeconds: delaySeconds)
        statusMessage = delaySeconds > 0
            ? "Notif uji dikirim dalam \(Int(delaySeconds)) dtk — kunci layar iPhone!"
            : "Notif uji terkirim ke Band!"
    }

    func runDemoSimulation() {
        stopSimulation()
        statusMessage = "Simulasi berjalan (cek Huawei Band 11)..."
        simulationTask = Task { [weak self] in
            guard let self else { return }
            let sequence: [BandNotificationPayload] = [
                BandNotificationPayload(
                    title: BandNotificationFormatter.routeStartTitle,
                    body: "Lurus 1.6 km • Jalan Raya Tonjong"
                ),
                BandNotificationPayload(
                    title: BandNotificationFormatter.rerouteTitle,
                    body: "Lurus 1.6 km • Jalan Raya Tonjong"
                ),
                BandNotificationPayload(
                    title: "➡️ Belok kanan",
                    body: "Belok kanan 200 m • Jalan Pemuda"
                ),
                BandNotificationPayload(
                    title: "➡️ Belok kanan",
                    body: "Belok kanan sekarang • Jalan Pemuda"
                ),
                BandNotificationPayload(
                    title: BandNotificationFormatter.arrivalTitle,
                    body: "Anda telah sampai di tujuan"
                )
            ]

            for (index, item) in sequence.enumerated() {
                if Task.isCancelled { return }
                self.dispatch(payload: item)
                if index < sequence.count - 1 {
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                }
            }
            if !Task.isCancelled {
                self.statusMessage = "Simulasi selesai"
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
        parsedSteps = usableSteps.map { BandNotificationFormatter.parseInstruction($0.instructions) }
        currentStepIndex = 0
        firedThresholds.removeAll()
        consecutiveOffRouteCount = 0

        guard let firstStep = parsedSteps.first else { return }
        let firstDistance = usableSteps.first?.distance ?? 0
        distanceToNextManeuver = firstDistance

        // Pre-mark thresholds already passed at start so we don't fire a duplicate alert immediately.
        for threshold in activeThresholds where firstDistance <= Double(threshold) + 25 {
            firedThresholds.insert(threshold)
        }

        let payload = isReroute
            ? BandNotificationFormatter.formatReroute(nextStep: firstStep, distanceMeters: firstDistance)
            : BandNotificationFormatter.formatRouteStart(firstStep: firstStep, distanceMeters: firstDistance)

        dispatch(payload: payload)
        statusMessage = isReroute ? "Rute diperbarui" : "Navigasi aktif"
    }

    private func handleLocationUpdate(_ location: CLLocation) {
        userLocation = location
        guard isNavigating, !parsedSteps.isEmpty, let dest = destination else { return }

        // Ignore wildly inaccurate GPS jumps
        guard location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 65 else { return }

        // 1. Arrival check
        let distToDest = RouteGeometry.distance(location.coordinate, dest.coordinate)
        if distToDest <= 30 {
            let arrival = BandNotificationPayload(
                title: BandNotificationFormatter.arrivalTitle,
                body: BandNotificationFormatter.formatBody(
                    maneuver: .arrive,
                    distanceMeters: 0,
                    roadName: dest.name
                )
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
                let payload = BandNotificationFormatter.formatManeuver(step: step, distanceMeters: stepDist)
                dispatch(payload: payload)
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

        let step = parsedSteps[currentStepIndex]
        // Find the smallest threshold crossed so fast speeds never skip an alert,
        // and mark all larger thresholds fired to avoid duplicate buzzes.
        let crossed = activeThresholds.filter { !firedThresholds.contains($0) && remaining <= Double($0) }
        if let targetThreshold = crossed.min() {
            for t in crossed {
                firedThresholds.insert(t)
            }
            _ = targetThreshold
            let payload = BandNotificationFormatter.formatManeuver(step: step, distanceMeters: remaining)
            dispatch(payload: payload)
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

    private func dispatch(payload: BandNotificationPayload, delaySeconds: TimeInterval = 0) {
        currentPayload = payload
        let entry = NavigationLogEntry(timestamp: Date(), title: payload.title, body: payload.body)
        logs.insert(entry, at: 0)
        if logs.count > 40 {
            logs.removeLast()
        }
        notificationService.send(
            payload: payload,
            replacePrevious: false,
            keepOnlyLatestInCenter: keepOnlyLatestNotification,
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
