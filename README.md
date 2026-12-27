# BandNav — Navigasi iOS ke Huawei Band 11

Aplikasi iOS native (Swift + SwiftUI + MapKit) untuk menampilkan notifikasi navigasi belokan (*turn-by-turn*) dan perubahan rute (`Rute berubah`) ke **Huawei Band 11** dengan format tampilan seperti foto referensi:

- **Judul**: `🔁 RUTE BERUBAH` atau arah belokan (`➡️ BELOK KANAN`, `⬅️ BELOK KIRI`, `⬆️ LURUS`, `🏁 TIBA DI TUJUAN`)
- **4 Gaya Layar di tab Band (`Tampilan`)** — terinspirasi antarmuka dark-mode pengaturan band:
  - **Lengkap**: jarak, panah belokan besar, nama jalan, progres, sisa jarak/waktu, dan ETA.
  - **Dua belokan**: belokan sekarang, petunjuk lajur simpang, dan belokan berikutnya.
  - **Peta**: pratinjau jalur gelap + ringkasan jarak, nama jalan, dan sisa perjalanan.
  - **Dasbor (default)**: kecepatan (`km/j`), arah kompas (`U 12°`), belokan, lajur, belokan berikutnya, progres, sisa jarak/waktu, dan ETA.
- **Toggle tambahan di tab Band**: **Matikan notifikasi**, **Getar menjelang belok**, dan tombol **Uji gaya \<Nama\> ke band**.
- **Gaya panah yang bisa dipilih** (tab **Band** / **Setelan**):
  - **Baris Panah Besar (default)**: menampilkan 3 panah besar (`➡️ ➡️ ➡️`) + jarak di baris pertama, dan nama jalan di baris kedua agar langsung terbaca saat berkendara.
  - **Panah Ganda**: 2 panah tebal (`➡️➡️`) + judul huruf kapital.
  - **Klasik (Foto)**: tampilan ringkas persis foto referensi (`🔁 Rute berubah` / `Lurus 1.6 km • Jalan Raya Tonjong`).
- **Filter Bundaran (Bunderan)**: bisa dimatikan dari tab **Setelan → Filter Manuver → Notifikasi bundaran (bunderan)** agar instruksi masuk/keluar bundaran tidak dikirim ke Huawei Band 11.
- **Ikon kuning di Band**: Ikon bawaan Huawei Health / ANCS iOS untuk aplikasi pihak ketiga (*Others*).

---

## Kenapa Tidak Bisa Langsung Menyadap Notifikasi Google Maps / Apple Maps?

Di **iOS**, Apple membatasi *sandbox* sehingga tidak ada aplikasi pihak ketiga yang bisa membaca notifikasi milik Google Maps, Waze, atau Apple Maps (berbeda dengan Android yang punya `NotificationListenerService`).

Solusinya di aplikasi ini:
1. Aplikasi **BandNav** sendiri menghitung rute gratis menggunakan **Apple MapKit (`MKDirections`)** — tanpa API key berbayar.
2. Kamu tetap bisa mencari lokasi di **Google Maps** lalu ketuk **Bagikan → BandNav** (lewat *Share Extension* bawaan) — atau salin tautan (`maps.app.goo.gl/...`) dan tempel ke tombol ikon tautan di tab **Peta**.
3. Saat GPS berjalan di latar belakang (*background location*), BandNav mengirim **Local Notification** berformat persis seperti foto.
4. Melalui **ANCS (Apple Notification Center Service)**, iPhone otomatis meneruskan notifikasi tersebut ke **Huawei Band 11** lengkap dengan getaran.

---

## Struktur Proyek

```
BandNav-iOS/
├── project.yml                              # Konfigurasi XcodeGen
├── .github/workflows/ios-build.yml          # Build .ipa otomatis via GitHub Actions (macOS)
├── BandNav/
│   ├── Info.plist                           # Izin lokasi latar belakang & URL scheme bandnav://
│   ├── Assets.xcassets/                     # Asset catalog (AppIcon)
│   ├── App/
│   │   ├── BandNavApp.swift                 # Entry point SwiftUI + handler onOpenURL
│   │   └── AppDelegate.swift                # Delegate notifikasi agar tetap tampil di foreground
│   ├── Models/
│   │   └── NavigationModels.swift           # Tipe manuver, emoji, payload notifikasi
│   ├── Services/
│   │   ├── BandNotificationFormatter.swift  # Formatter persis foto + parser instruksi ID/EN
│   │   ├── BandNotificationService.swift    # Pengirim Local Notification untuk ANCS Band 11
│   │   ├── MapsURLParser.swift              # Parser link Google Maps / Apple Maps / koordinat
│   │   ├── RouteGeometry.swift              # Hitung jarak ke polyline & sisa jarak belokan
│   │   └── NavigationEngine.swift           # Mesin GPS, deteksi keluar jalur, & simulasi
│   └── Views/
│       ├── ContentView.swift                # Tab utama (Peta, Band, Setelan)
│       ├── RouteMapView.swift               # Wrapper MKMapView + garis rute biru
│       ├── MapNavigationView.swift          # Pencarian, tempel tautan Maps, Start/Stop
│       ├── BandPreviewView.swift            # Mockup Huawei Band 11 + tombol uji persis foto
│       └── SettingsView.swift               # Izin, jarak pengingat, sensitivitas reroute
├── BandNavShareExtension/
│   ├── Info.plist                           # Activation rule untuk URL & teks dari Maps
│   └── ShareViewController.swift            # Handler Bagikan -> BandNav (iOS 16–18+)
└── BandNavTests/
    └── BandNotificationFormatterTests.swift # Unit test format foto, jarak, & parser URL
```

---

## Cara Build & Pasang ke iPhone

> Karena build native iOS membutuhkan macOS + Xcode, dari **Windows** kamu bisa memakai **GitHub Actions** (opsi paling mudah & gratis):

### Opsi A: Build dari Windows lewat GitHub Actions + Sideloadly / AltStore
1. Upload folder `BandNav-iOS` ke repository GitHub baru.
2. Buka tab **Actions** → workflow **Build iOS (BandNav)** akan otomatis jalan di runner `macos-15`, menjalankan unit test, lalu menghasilkan file **`BandNav-unsigned.ipa`**.
3. Download artifact **`BandNav-unsigned-ipa`**.
4. Install ke iPhone memakai **Sideloadly** atau **AltStore** dengan Apple ID kamu (gratis, perpanjang tiap 7 hari untuk akun gratis).

### Opsi B: Build langsung di Mac (Xcode)
```bash
brew install xcodegen
cd BandNav-iOS
xcodegen generate
open BandNav.xcodeproj
```
1. Pilih target **BandNav** → tab **Signing & Capabilities** → pilih **Team** Apple ID kamu.
2. Ubah **Bundle Identifier** jika bentrok (misal `id.namamu.bandnav`).
3. Sambungkan iPhone → tekan **Run (⌘R)**.

---

## Pengaturan Wajib di iPhone & Huawei Band 11

1. **Pengaturan iPhone → Bluetooth** → ketuk ikon **(i)** di sebelah **Huawei Band 11** → aktifkan **Bagikan Notifikasi Sistem**.
2. **Pengaturan iPhone → Notifikasi → BandNav** → aktifkan **Izinkan Notifikasi**, **Layar Terkunci**, **Pusat Notifikasi**, **Spanduk**, **Bunyi**, dan set **Tampilkan Pratinjau: Selalu**.
3. **Pengaturan iPhone → Privasi & Keamanan → Layanan Lokasi → BandNav** → pilih **Selalu** agar navigasi tetap aktif saat layar iPhone terkunci.
4. **Aplikasi Huawei Health → Perangkat → Huawei Band 11 → Notifikasi** → aktifkan notifikasi dan centang **BandNav** (atau kategori **Lainnya** jika belum muncul).
5. Buka tab **Band** di aplikasi BandNav → tekan **Kirim Notif Uji (Persis Foto • 3 dtk)** → segera kunci layar iPhone → pastikan muncul di Huawei Band 11 persis:
   - Judul: `🔁 Rute berubah`
   - Isi: `Lurus 1.6 km • Jalan Raya Tonjong`

> **Catatan Time-Sensitive Notifications**: Sengaja tidak diaktifkan di file entitlements agar bisa langsung di-*sign* dengan Apple ID gratis (Personal Team) maupun Sideloadly. Jika kamu memakai akun **Apple Developer Program berbayar**, kamu bisa menambahkan capability *Time Sensitive Notifications* di Xcode lalu mengatur `content.interruptionLevel = .timeSensitive` di `BandNotificationService.swift`.

---

## URL Scheme

Kamu juga bisa membuka navigasi langsung dari Apple Shortcuts / skrip lain:

```
bandnav://navigate?lat=-6.3123&lng=106.7456&name=Tujuan
```
