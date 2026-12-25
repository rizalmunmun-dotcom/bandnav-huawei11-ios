import SwiftUI
import MapKit
import UIKit

struct MapNavigationView: View {
    @EnvironmentObject private var navigator: NavigationEngine

    @State private var searchText = ""
    @State private var searchResults: [SavedDestination] = []
    @State private var isSearching = false
    @State private var followUser = true
    @State private var showPasteSheet = false
    @State private var pastedLink = ""
    @State private var pasteError: String?

    var body: some View {
        ZStack(alignment: .top) {
            RouteMapView(
                route: navigator.activeRoute,
                destination: navigator.destination,
                userLocation: navigator.userLocation,
                followUser: $followUser
            )
            .ignoresSafeArea(edges: .top)

            VStack(spacing: 10) {
                searchHeader

                if !searchResults.isEmpty {
                    searchResultsList
                } else if let payload = navigator.currentPayload, navigator.isNavigating {
                    activeBanner(payload)
                }

                Spacer()

                bottomPanel
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .sheet(isPresented: $showPasteSheet) {
            pasteLinkSheet
        }
        .onAppear {
            navigator.startLocationUpdates()
        }
    }

    private var searchHeader: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Cari tujuan atau tempel alamat...", text: $searchText)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.search)
                    .onSubmit {
                        Task { await performSearch() }
                    }
                if isSearching {
                    ProgressView()
                        .scaleEffect(0.85)
                } else if !searchText.isEmpty {
                    Button {
                        searchText = ""
                        searchResults = []
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))

            Button {
                pasteError = nil
                showPasteSheet = true
            } label: {
                Image(systemName: "link.badge.plus")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(Color.blue, in: RoundedRectangle(cornerRadius: 12))
            }
            .accessibilityLabel("Tempel tautan Google Maps atau Apple Maps")

            Button {
                followUser = true
            } label: {
                Image(systemName: "location.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 42, height: 42)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
            .accessibilityLabel("Pusatkan ke lokasi saat ini")
        }
    }

    private var searchResultsList: some View {
        VStack(spacing: 0) {
            ForEach(searchResults) { place in
                Button {
                    searchResults = []
                    searchText = place.name
                    Task {
                        await navigator.startNavigation(to: place)
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.title3)
                            .foregroundColor(.red)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(place.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                            Text(place.subtitle)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "arrow.turn.up.right")
                            .foregroundColor(.blue)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
                if place.id != searchResults.last?.id {
                    Divider().padding(.leading, 46)
                }
            }
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private func activeBanner(_ payload: BandNotificationPayload) -> some View {
        let badgeColor: Color = {
            if navigator.currentManeuver == .arrive { return .green }
            if navigator.currentIsReroute { return .orange }
            return .blue
        }()

        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(badgeColor)
                    .frame(width: 64, height: 64)
                Image(systemName: navigator.currentManeuver.sfSymbolName)
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(payload.title)
                    .font(.title3.weight(.bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                Text(payload.body)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white.opacity(0.95))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.black.opacity(0.88), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
    }

    private var bottomPanel: some View {
        VStack(spacing: 10) {
            if let dest = navigator.destination {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dest.name)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        HStack(spacing: 6) {
                            Text(navigator.statusMessage)
                            if let route = navigator.activeRoute {
                                Text("• \(BandNotificationFormatter.formatDistance(route.distance))")
                            }
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                    Spacer()

                    if navigator.isNavigating {
                        Button(role: .destructive) {
                            navigator.stopNavigation()
                        } label: {
                            Text("Stop")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Color.red, in: Capsule())
                                .foregroundColor(.white)
                        }
                    } else {
                        Button {
                            Task { await navigator.startNavigation(to: dest) }
                        } label: {
                            Text("Mulai")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Color.blue, in: Capsule())
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding(14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            } else {
                HStack {
                    Image(systemName: "info.circle.fill")
                        .foregroundColor(.blue)
                    Text("Cari tujuan atau tempel tautan Google Maps untuk mulai kirim notif ke Huawei Band 11.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private var pasteLinkSheet: some View {
        NavigationStack {
            Form {
                Section("Tautan Google Maps / Apple Maps") {
                    TextField("https://maps.app.goo.gl/...", text: $pastedLink, axis: .vertical)
                        .lineLimit(2...5)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Tempel dari Clipboard") {
                        if let text = UIPasteboard.general.string {
                            pastedLink = text
                            pasteError = nil
                        }
                    }
                }

                if let pasteError {
                    Section {
                        Text(pasteError)
                            .foregroundColor(.red)
                            .font(.footnote)
                    }
                }

                Section("Format yang Didukung") {
                    Text("• Tautan pendek Google Maps (maps.app.goo.gl)")
                    Text("• Tautan penuh Google Maps (@lat,lng atau !3d!4d)")
                    Text("• Tautan Apple Maps (maps.apple.com/?ll=...)")
                    Text("• Koordinat langsung: -6.2088, 106.8456")
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
            .navigationTitle("Impor Tujuan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { showPasteSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Mulai Rute") {
                        Task {
                            guard let parsed = await MapsURLParser.resolveAndParse(pastedLink) else {
                                pasteError = "Tautan atau koordinat belum valid."
                                return
                            }
                            let dest = SavedDestination(
                                name: parsed.label ?? "Tujuan Pilihan",
                                subtitle: String(format: "%.5f, %.5f", parsed.coordinate.latitude, parsed.coordinate.longitude),
                                coordinate: parsed.coordinate
                            )
                            showPasteSheet = false
                            pastedLink = ""
                            await navigator.startNavigation(to: dest)
                        }
                    }
                    .disabled(pastedLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func performSearch() async {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }

        // If the user pasted a map URL or coordinate directly into search bar, route immediately
        if let parsed = await MapsURLParser.resolveAndParse(query) {
            let dest = SavedDestination(
                name: parsed.label ?? "Tujuan Pilihan",
                subtitle: String(format: "%.5f, %.5f", parsed.coordinate.latitude, parsed.coordinate.longitude),
                coordinate: parsed.coordinate
            )
            searchResults = []
            await navigator.startNavigation(to: dest)
            return
        }

        isSearching = true
        defer { isSearching = false }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let loc = navigator.userLocation {
            request.region = MKCoordinateRegion(
                center: loc.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.3, longitudeDelta: 0.3)
            )
        }

        do {
            let response = try await MKLocalSearch(request: request).start()
            searchResults = response.mapItems.prefix(6).map { item in
                let subtitleParts = [
                    item.placemark.thoroughfare,
                    item.placemark.subLocality,
                    item.placemark.locality
                ].compactMap { $0 }
                return SavedDestination(
                    name: item.name ?? query,
                    subtitle: subtitleParts.isEmpty ? "Lokasi" : subtitleParts.joined(separator: ", "),
                    coordinate: item.placemark.coordinate
                )
            }
        } catch {
            searchResults = []
            navigator.statusMessage = "Pencarian gagal, coba kata kunci lain"
        }
    }
}
