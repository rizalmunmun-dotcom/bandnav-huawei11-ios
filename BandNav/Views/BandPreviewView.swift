import SwiftUI

struct BandPreviewView: View {
    @EnvironmentObject private var navigator: NavigationEngine

    private var previewPayload: BandNotificationPayload {
        if let active = navigator.currentPayload, navigator.isNavigating {
            return active
        }
        return navigator.previewSamplePayload()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    huaweiBandMockup(payload: previewPayload)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Gaya Panah di Band")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                        Picker("Gaya Panah", selection: $navigator.arrowStyle) {
                            ForEach(ArrowStyle.allCases) { style in
                                Text(style.displayName).tag(style)
                            }
                        }
                        .pickerStyle(.segmented)
                        Text(navigator.arrowStyle.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(spacing: 12) {
                        Button {
                            navigator.sendExactPhotoTestNotification(delaySeconds: 3)
                        } label: {
                            Label("Kirim Notif Uji (3 dtk)", systemImage: "paperplane.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            navigator.runDemoSimulation()
                        } label: {
                            let count = navigator.notifyRoundabouts ? 6 : 5
                            Label("Simulasi Rute (\(count) Notifikasi)", systemImage: "play.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.bordered)
                    }

                    Text(navigator.statusMessage)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)

                    if !navigator.logs.isEmpty {
                        logSection
                    }
                }
                .padding(16)
            }
            .navigationTitle("Pratinjau Band 11")
            .toolbar {
                if !navigator.logs.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Bersihkan") {
                            navigator.clearLogs()
                        }
                    }
                }
            }
        }
    }

    private func huaweiBandMockup(payload: BandNotificationPayload) -> some View {
        VStack(spacing: 0) {
            // Bezel simulating Huawei Band 11 rectangular display
            VStack(spacing: 10) {
                VStack(spacing: 2) {
                    Text(currentTimeString)
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                    Text(currentDateString)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.85))
                }
                .padding(.top, 8)

                // Notification card mirroring Huawei Band 11 ANCS "Other app" card
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(Color(red: 1.0, green: 0.80, blue: 0.22))
                                .frame(width: 24, height: 24)
                            Image(systemName: "ellipsis.message.fill")
                                .font(.system(size: 12))
                                .foregroundColor(.white)
                        }
                        Text("1 mnt yang lalu")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.75))
                        Spacer()
                    }

                    Text(payload.title)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(payload.body)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(.white.opacity(0.95))
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(3)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 16))

                Spacer(minLength: 10)
            }
            .padding(14)
            .frame(width: 226, height: 340)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 34))
            .overlay(
                RoundedRectangle(cornerRadius: 34)
                    .stroke(Color.gray.opacity(0.55), lineWidth: 5)
            )
            .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
        }
        .padding(.vertical, 6)
    }

    private var logSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Riwayat Notifikasi Terkirim")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.secondary)

            ForEach(navigator.logs) { entry in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(entry.title)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(entry.timestamp, style: .time)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    Text(entry.body)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var currentTimeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: Date())
    }

    private var currentDateString: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.dateFormat = "MM/dd EEE"
        return formatter.string(from: Date()).replacingOccurrences(of: ".", with: "")
    }
}
