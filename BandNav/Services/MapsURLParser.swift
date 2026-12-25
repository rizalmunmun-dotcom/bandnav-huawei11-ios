import Foundation
import CoreLocation

enum MapsURLParser {
    struct Result: Equatable {
        let coordinate: CLLocationCoordinate2D
        let label: String?

        static func == (lhs: Result, rhs: Result) -> Bool {
            abs(lhs.coordinate.latitude - rhs.coordinate.latitude) < 1e-6 &&
            abs(lhs.coordinate.longitude - rhs.coordinate.longitude) < 1e-6 &&
            lhs.label == rhs.label
        }
    }

    /// Parses coordinates from pasted Google Maps, Apple Maps, geo:, bandnav:// URLs,
    /// or plain "lat, lng" text.
    static func parse(_ rawInput: String) -> Result? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. Plain coordinate pair: "-6.2088, 106.8456"
        if let plain = extractCoordinatePair(from: trimmed) {
            return Result(coordinate: plain, label: nil)
        }

        // 2. URL formats
        guard let url = URL(string: trimmed) else { return nil }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let queryItems = components?.queryItems ?? []

        func queryValue(_ names: [String]) -> String? {
            queryItems.first { item in
                names.contains(item.name.lowercased())
            }?.value
        }

        let label = queryValue(["q", "label", "name", "destination"])
            .flatMap { value in
                extractCoordinatePair(from: value) == nil ? value : nil
            }

        // bandnav://navigate?lat=-6.2&lng=106.8&name=Tujuan
        if let latStr = queryValue(["lat", "latitude"]),
           let lngStr = queryValue(["lng", "lon", "longitude"]),
           let lat = Double(latStr),
           let lng = Double(lngStr),
           isValidCoordinate(lat: lat, lng: lng) {
            return Result(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng), label: label)
        }

        // Apple Maps: ll=, daddr= | Google Maps: destination=, query=, q=, center=
        for key in ["daddr", "destination", "ll", "query", "q", "center"] {
            if let value = queryValue([key]), let coord = extractCoordinatePair(from: value) {
                return Result(coordinate: coord, label: label)
            }
        }

        // Google Maps !3dLAT!4dLNG pin coordinate (more accurate than @viewport center)
        if let pin = extractGooglePinCoordinate(from: trimmed) {
            return Result(coordinate: pin, label: extractGooglePlaceName(from: url.path) ?? label)
        }

        // Google Maps @LAT,LNG,ZOOM
        if let atCoord = extractAtCoordinate(from: trimmed) {
            return Result(coordinate: atCoord, label: extractGooglePlaceName(from: url.path) ?? label)
        }

        return nil
    }

    /// Extracts the first http(s) URL inside multi-line shared text (e.g., Google Maps share sheet).
    static func firstURLString(in text: String) -> String? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return detector.firstMatch(in: text, options: [], range: range)?.url?.absoluteString
    }

    /// Resolves short links like `https://maps.app.goo.gl/...` by following HTTP redirects.
    static func resolveAndParse(_ rawInput: String) async -> Result? {
        let extracted = firstURLString(in: rawInput) ?? rawInput
        if let direct = parse(extracted) {
            return direct
        }

        let trimmed = extracted.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let host = url.host?.lowercased(),
              host.contains("goo.gl") || host.contains("g.co") || host.contains("maps.google") || host.contains("maps.apple") else {
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 8

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let finalURL = response.url?.absoluteString {
                return parse(finalURL)
            }
        } catch {
            // Fall back to GET in case HEAD is rejected
            var getRequest = URLRequest(url: url)
            getRequest.httpMethod = "GET"
            getRequest.timeoutInterval = 8
            if let (_, response) = try? await URLSession.shared.data(for: getRequest),
               let finalURL = response.url?.absoluteString {
                return parse(finalURL)
            }
        }
        return nil
    }

    private static func extractCoordinatePair(from text: String) -> CLLocationCoordinate2D? {
        let pattern = #"^\s*(-?\d{1,2}\.\d+)\s*,\s*(-?\d{1,3}\.\d+)\s*$"#
        guard let pair = firstTwoDoubles(matching: pattern, in: text),
              isValidCoordinate(lat: pair.0, lng: pair.1) else {
            return nil
        }
        return CLLocationCoordinate2D(latitude: pair.0, longitude: pair.1)
    }

    private static func extractGooglePinCoordinate(from text: String) -> CLLocationCoordinate2D? {
        let pattern = #"!3d(-?\d{1,2}\.\d+)!4d(-?\d{1,3}\.\d+)"#
        guard let pair = firstTwoDoubles(matching: pattern, in: text),
              isValidCoordinate(lat: pair.0, lng: pair.1) else {
            return nil
        }
        return CLLocationCoordinate2D(latitude: pair.0, longitude: pair.1)
    }

    private static func extractAtCoordinate(from text: String) -> CLLocationCoordinate2D? {
        let pattern = #"@(-?\d{1,2}\.\d+),(-?\d{1,3}\.\d+)"#
        guard let pair = firstTwoDoubles(matching: pattern, in: text),
              isValidCoordinate(lat: pair.0, lng: pair.1) else {
            return nil
        }
        return CLLocationCoordinate2D(latitude: pair.0, longitude: pair.1)
    }

    private static func extractGooglePlaceName(from path: String) -> String? {
        let parts = path.split(separator: "/")
        guard let placeIdx = parts.firstIndex(of: "place"), placeIdx + 1 < parts.count else {
            return nil
        }
        let raw = String(parts[placeIdx + 1]).replacingOccurrences(of: "+", with: " ")
        return raw.removingPercentEncoding
    }

    private static func firstTwoDoubles(matching pattern: String, in text: String) -> (Double, Double)? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              let firstRange = Range(match.range(at: 1), in: text),
              let secondRange = Range(match.range(at: 2), in: text),
              let first = Double(text[firstRange]),
              let second = Double(text[secondRange]) else {
            return nil
        }
        return (first, second)
    }

    private static func isValidCoordinate(lat: Double, lng: Double) -> Bool {
        lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180
    }
}
