import SwiftUI
import MapKit

struct RouteMapView: UIViewRepresentable {
    let route: MKRoute?
    let destination: SavedDestination?
    let userLocation: CLLocation?
    @Binding var followUser: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = true
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.userTrackingMode = .follow
        mapView.pointOfInterestFilter = .includingAll

        // Default initial focus around Indonesia until GPS fixes
        let defaultRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: -6.2088, longitude: 106.8456),
            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
        )
        mapView.setRegion(defaultRegion, animated: false)
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.parent = self

        // Update route overlay
        let currentOverlays = mapView.overlays
        if let route {
            let needsReplace = currentOverlays.count != 1 || (currentOverlays.first as? MKPolyline) !== route.polyline
            if needsReplace {
                mapView.removeOverlays(currentOverlays)
                mapView.addOverlay(route.polyline)
                let rect = route.polyline.boundingMapRect
                let padding = UIEdgeInsets(top: 120, left: 48, bottom: 220, right: 48)
                mapView.setVisibleMapRect(rect, edgePadding: padding, animated: true)
            }
        } else if !currentOverlays.isEmpty {
            mapView.removeOverlays(currentOverlays)
        }

        // Update destination pin
        let existingPins = mapView.annotations.compactMap { $0 as? MKPointAnnotation }
        if let destination {
            let samePin = existingPins.count == 1 &&
                abs(existingPins[0].coordinate.latitude - destination.coordinate.latitude) < 1e-6 &&
                abs(existingPins[0].coordinate.longitude - destination.coordinate.longitude) < 1e-6
            if !samePin {
                mapView.removeAnnotations(existingPins)
                let pin = MKPointAnnotation()
                pin.coordinate = destination.coordinate
                pin.title = destination.name
                pin.subtitle = destination.subtitle
                mapView.addAnnotation(pin)
            }
        } else if !existingPins.isEmpty {
            mapView.removeAnnotations(existingPins)
        }

        if followUser, let loc = userLocation, route == nil {
            let region = MKCoordinateRegion(
                center: loc.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
            )
            mapView.setRegion(region, animated: true)
            DispatchQueue.main.async {
                self.followUser = false
            }
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: RouteMapView

        init(_ parent: RouteMapView) {
            self.parent = parent
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polyline = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                renderer.strokeColor = UIColor.systemBlue
                renderer.lineWidth = 6
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
