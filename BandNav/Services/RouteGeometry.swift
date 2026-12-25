import Foundation
import MapKit
import CoreLocation

enum RouteGeometry {
    /// Extracts coordinates from an `MKPolyline`.
    static func coordinates(from polyline: MKPolyline) -> [CLLocationCoordinate2D] {
        var coords = [CLLocationCoordinate2D](
            repeating: kCLLocationCoordinate2DInvalid,
            count: polyline.pointCount
        )
        polyline.getCoordinates(&coords, range: NSRange(location: 0, length: polyline.pointCount))
        return coords
    }

    /// Minimum distance in meters from `point` to any segment of `polylineCoords`.
    static func distanceToPolyline(
        from point: CLLocationCoordinate2D,
        polylineCoords: [CLLocationCoordinate2D]
    ) -> CLLocationDistance {
        guard polylineCoords.count >= 2 else {
            guard let only = polylineCoords.first else { return .greatestFiniteMagnitude }
            return distance(point, only)
        }

        var best = CLLocationDistance.greatestFiniteMagnitude
        for idx in 0..<(polylineCoords.count - 1) {
            let d = distanceToSegment(
                point: point,
                start: polylineCoords[idx],
                end: polylineCoords[idx + 1]
            )
            if d < best { best = d }
        }
        return best
    }

    /// Computes remaining distance from `point` to the end of a step polyline.
    static func remainingDistanceAlongPolyline(
        from point: CLLocationCoordinate2D,
        polylineCoords: [CLLocationCoordinate2D]
    ) -> CLLocationDistance {
        guard polylineCoords.count >= 2 else {
            guard let only = polylineCoords.first else { return 0 }
            return distance(point, only)
        }

        var bestSegmentIndex = 0
        var bestDistance = CLLocationDistance.greatestFiniteMagnitude
        var bestProjection = polylineCoords[0]

        for idx in 0..<(polylineCoords.count - 1) {
            let result = project(
                point: point,
                ontoSegmentStart: polylineCoords[idx],
                end: polylineCoords[idx + 1]
            )
            if result.distance < bestDistance {
                bestDistance = result.distance
                bestSegmentIndex = idx
                bestProjection = result.projected
            }
        }

        var remaining = distance(bestProjection, polylineCoords[bestSegmentIndex + 1])
        if bestSegmentIndex + 1 < polylineCoords.count - 1 {
            for idx in (bestSegmentIndex + 1)..<(polylineCoords.count - 1) {
                remaining += distance(polylineCoords[idx], polylineCoords[idx + 1])
            }
        }
        return remaining
    }

    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> CLLocationDistance {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    private static func distanceToSegment(
        point: CLLocationCoordinate2D,
        start: CLLocationCoordinate2D,
        end: CLLocationCoordinate2D
    ) -> CLLocationDistance {
        project(point: point, ontoSegmentStart: start, end: end).distance
    }

    private static func project(
        point: CLLocationCoordinate2D,
        ontoSegmentStart start: CLLocationCoordinate2D,
        end: CLLocationCoordinate2D
    ) -> (projected: CLLocationCoordinate2D, distance: CLLocationDistance) {
        let p = MKMapPoint(point)
        let a = MKMapPoint(start)
        let b = MKMapPoint(end)

        let abx = b.x - a.x
        let aby = b.y - a.y
        let abLenSq = abx * abx + aby * aby
        guard abLenSq > 0 else {
            return (start, p.distance(to: a))
        }

        let t = max(0, min(1, ((p.x - a.x) * abx + (p.y - a.y) * aby) / abLenSq))
        let proj = MKMapPoint(x: a.x + t * abx, y: a.y + t * aby)
        return (proj.coordinate, p.distance(to: proj))
    }
}
