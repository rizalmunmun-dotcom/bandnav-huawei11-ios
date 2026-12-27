import SwiftUI

struct BandPreviewView: View {
    var body: some View {
        NavigationStack {
            BandDisplaySettingsContent()
        }
        .preferredColorScheme(.dark)
    }
}

struct BandDisplaySettingsContent: View {
    @EnvironmentObject private var navigator: NavigationEngine
    @State private var showSavedFeedback = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    private var previewSnapshot: NavigationSnapshot {
        navigator.isNavigating ? navigator.activeSnapshot : .sample
    }

    private var cardSurface: Color {
        Color(red: 0.11, green: 0.11, blue: 0.12)
    }

    private var accentBlue: Color {
        Color(red: 0.09, green: 0.52, blue: 1.0)
    }

    var body: some View {
        ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Section header: GAYA LAYAR
                    VStack(alignment: .leading, spacing: 14) {
                        Text("GAYA LAYAR")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(Color(white: 0.6))
                            .padding(.horizontal, 4)

                        LazyVGrid(columns: gridColumns, spacing: 20) {
                            ForEach(BandDisplayStyle.allCases) { style in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        navigator.displayStyle = style
                                        showSavedFeedback = true
                                    }
                                } label: {
                                    BandScreenMiniPreview(
                                        style: style,
                                        snapshot: previewSnapshot,
                                        isSelected: navigator.displayStyle == style
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text(navigator.displayStyle.description)
                            .font(.footnote)
                            .foregroundColor(Color(white: 0.62))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                    }

                    // Saved confirmation pill
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(showSavedFeedback ? .white : Color(white: 0.7))
                            Text("Gaya \(navigator.displayStyle.displayName) tersimpan")
                                .font(.body.weight(.semibold))
                                .foregroundColor(Color(white: 0.78))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        Text("Dipakai di band setiap kali navigasi.")
                            .font(.caption)
                            .foregroundColor(Color(white: 0.56))
                            .padding(.horizontal, 8)
                    }

                    // Toggles card matching reference screenshot
                    VStack(alignment: .leading, spacing: 8) {
                        VStack(spacing: 0) {
                            HStack {
                                Text("Matikan notifikasi")
                                    .font(.body)
                                    .foregroundColor(.white)
                                Spacer()
                                Toggle("", isOn: $navigator.notificationsMuted)
                                    .labelsHidden()
                                    .tint(Color(red: 0.20, green: 0.84, blue: 0.40))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)

                            Divider()
                                .background(Color.white.opacity(0.10))
                                .padding(.leading, 16)

                            HStack {
                                Text("Getar menjelang belok")
                                    .font(.body)
                                    .foregroundColor(.white)
                                Spacer()
                                Toggle("", isOn: $navigator.vibrateBeforeTurn)
                                    .labelsHidden()
                                    .tint(Color(red: 0.20, green: 0.84, blue: 0.40))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                        .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        Text("Bersiap: getar saat mendekati belokan. Belok sekarang: getar saat jarak ≤ 25 m. Pada Huawei Band 11 lewat iPhone (ANCS), pola getar mengikuti pengaturan notifikasi iOS.")
                            .font(.caption)
                            .foregroundColor(Color(white: 0.56))
                            .padding(.horizontal, 8)
                    }

                    // Primary test button matching screenshot
                    Button {
                        navigator.sendStyleTestNotification(delaySeconds: 3)
                    } label: {
                        Text("Uji gaya \(navigator.displayStyle.displayName) ke band")
                            .font(.body.weight(.medium))
                            .foregroundColor(accentBlue)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 15)
                            .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    // Live text preview as actually received on Huawei Band 11 via ANCS
                    ancsPreviewCard

                    // Additional arrow & filter controls
                    VStack(alignment: .leading, spacing: 12) {
                        Text("FORMAT PANAH & FILTER")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(Color(white: 0.6))
                            .padding(.horizontal, 4)

                        VStack(spacing: 12) {
                            Picker("Gaya Panah", selection: $navigator.arrowStyle) {
                                ForEach(ArrowStyle.allCases) { style in
                                    Text(style.displayName).tag(style)
                                }
                            }
                            .pickerStyle(.segmented)

                            HStack {
                                Text("Notifikasi bundaran (bunderan)")
                                    .font(.subheadline)
                                    .foregroundColor(.white)
                                Spacer()
                                Toggle("", isOn: $navigator.notifyRoundabouts)
                                    .labelsHidden()
                                    .tint(Color(red: 0.20, green: 0.84, blue: 0.40))
                            }
                        }
                        .padding(14)
                        .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        HStack(spacing: 10) {
                            Button {
                                navigator.sendExactPhotoTestNotification(delaySeconds: 3)
                            } label: {
                                Text("Uji Foto Klasik")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .foregroundColor(.white)
                                    .background(cardSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }

                            Button {
                                navigator.runDemoSimulation()
                            } label: {
                                let count = navigator.notifyRoundabouts ? 6 : 5
                                Text("Simulasi (\(count))")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .foregroundColor(.white)
                                    .background(accentBlue, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }

                    Text(navigator.statusMessage)
                        .font(.footnote)
                        .foregroundColor(Color(white: 0.65))
                        .frame(maxWidth: .infinity, alignment: .center)

                    if !navigator.logs.isEmpty {
                        logSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Tampilan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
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

    private var ancsPreviewCard: some View {
        let payload = navigator.previewSamplePayload()
        return VStack(alignment: .leading, spacing: 8) {
            Text("CONTOH TEKS DI HUAWEI BAND 11 (ANCS)")
                .font(.caption.weight(.semibold))
                .foregroundColor(Color(white: 0.6))
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(Color(red: 1.0, green: 0.80, blue: 0.22))
                            .frame(width: 22, height: 22)
                        Image(systemName: "ellipsis.message.fill")
                            .font(.system(size: 11))
                            .foregroundColor(.white)
                    }
                    Text("Sekarang")
                        .font(.caption)
                        .foregroundColor(Color(white: 0.65))
                    Spacer()
                    if navigator.notificationsMuted {
                        Text("BISU")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(.orange)
                    }
                }

                Text(payload.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text(payload.body)
                    .font(.subheadline)
                    .foregroundColor(Color.white.opacity(0.9))
                    .lineSpacing(3)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private var logSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("RIWAYAT NOTIFIKASI TERKIRIM")
                .font(.caption.weight(.semibold))
                .foregroundColor(Color(white: 0.6))
                .padding(.horizontal, 4)

            ForEach(navigator.logs) { entry in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(entry.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                        Spacer()
                        Text(entry.timestamp, style: .time)
                            .font(.caption2)
                            .foregroundColor(Color(white: 0.58))
                    }
                    Text(entry.body)
                        .font(.caption)
                        .foregroundColor(Color(white: 0.72))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(cardSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }
}
