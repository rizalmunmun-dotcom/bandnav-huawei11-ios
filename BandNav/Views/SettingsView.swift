import SwiftUI
import CoreLocation
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var navigator: NavigationEngine

    var body: some View {
        NavigationStack {
            Form {
                Section("Status Izin iPhone") {
                    permissionRow(
                        title: "Notifikasi iOS",
                        ok: navigator.notificationGranted,
                        detail: navigator.notificationGranted ? "Aktif" : "Belum diizinkan"
                    )
                    permissionRow(
                        title: "Lokasi Latar Belakang",
                        ok: navigator.locationAuthStatus == .authorizedAlways,
                        detail: locationStatusLabel
                    )

                    Button("Minta Semua Izin") {
                        Task { await navigator.requestAllPermissions() }
                    }

                    if navigator.locationAuthStatus == .authorizedWhenInUse {
                        Button("Ubah ke 'Selalu Izinkan'") {
                            navigator.requestAlwaysLocation()
                        }
                    }

                    Button("Buka Pengaturan iPhone") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }

                Section {
                    NavigationLink {
                        BandDisplaySettingsContent()
                    } label: {
                        HStack {
                            Text("Gaya layar")
                            Spacer()
                            Text(navigator.displayStyle.displayName)
                                .foregroundColor(.secondary)
                        }
                    }
                    Picker("Gaya panah", selection: $navigator.arrowStyle) {
                        ForEach(ArrowStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    Toggle("Matikan notifikasi", isOn: $navigator.notificationsMuted)
                    Toggle("Getar menjelang belok", isOn: $navigator.vibrateBeforeTurn)
                    Text(navigator.displayStyle.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                } header: {
                    Text("Tampilan Band")
                }

                Section {
                    Toggle("Notifikasi bundaran (bunderan)", isOn: $navigator.notifyRoundabouts)
                } header: {
                    Text("Filter Manuver")
                } footer: {
                    Text("Jika dimatikan, peringatan masuk atau keluar bundaran tidak dikirim ke Huawei Band 11 (termasuk saat mulai rute & perubahan rute).")
                }

                Section("Pengingat Jarak Belokan") {
                    Toggle("1.0 km sebelum belok", isOn: $navigator.notifyAt1000m)
                    Toggle("500 m sebelum belok", isOn: $navigator.notifyAt500m)
                    Toggle("200 m sebelum belok", isOn: $navigator.notifyAt200m)
                    Toggle("50 m sebelum belok", isOn: $navigator.notifyAt50m)
                }

                Section("Deteksi Rute Berubah") {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Batas keluar jalur")
                            Spacer()
                            Text("\(Int(navigator.offRouteThresholdMeters)) m")
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $navigator.offRouteThresholdMeters, in: 25...120, step: 5)
                    }
                    Toggle("Hanya simpan notif terbaru di iPhone", isOn: $navigator.keepOnlyLatestNotification)
                }

                Section("Panduan Pairing Huawei Band 11") {
                    Label("Bluetooth iPhone → (i) Huawei Band 11 → aktifkan Bagikan Notifikasi Sistem", systemImage: "1.circle.fill")
                    Label("Aplikasi Huawei Health → Perangkat → Notifikasi → aktifkan Notifikasi", systemImage: "2.circle.fill")
                    Label("Di daftar aplikasi Huawei Health, aktifkan BandNav (atau Aplikasi Lainnya)", systemImage: "3.circle.fill")
                    Label("Pastikan Pratinjau Notifikasi iOS disetel 'Selalu' agar teks tampil di Band", systemImage: "4.circle.fill")
                    Label("Biarkan Huawei Health tetap berjalan di latar belakang saat berkendara", systemImage: "5.circle.fill")
                }
                .font(.footnote)
            }
            .navigationTitle("Setelan")
            .onAppear {
                Task { await navigator.refreshPermissions() }
            }
        }
    }

    private func permissionRow(title: String, ok: Bool, detail: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(detail)
                .font(.caption)
                .foregroundColor(ok ? .green : .orange)
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundColor(ok ? .green : .orange)
        }
    }

    private var locationStatusLabel: String {
        switch navigator.locationAuthStatus {
        case .authorizedAlways: return "Selalu Aktif"
        case .authorizedWhenInUse: return "Hanya Saat Dibuka"
        case .denied, .restricted: return "Ditolak"
        case .notDetermined: return "Belum Diatur"
        @unknown default: return "Tidak diketahui"
        }
    }
}
