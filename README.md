<<<<<<< HEAD
# Hybrid Energy — Dashboard App (Flutter + Firebase Realtime Database)

Aplikasi monitoring Turbine, Solar Panel, Baterai, Tandon Air, serta History & Jadwal
untuk Pompa Tandon dan Pembersih Panel — kini terhubung ke **Firebase Realtime Database**.

## Yang sudah terhubung ke Firebase

- **JADWAL POMPA TANDON** & **JADWAL PEMBERSIH PANEL**: dibaca **realtime**
  (pakai `.onValue` listener) dari Firebase — begitu ada perubahan data di
  Firebase (dari app manapun atau dari Firebase Console), tampilan otomatis
  ter-update tanpa refresh.
- Tombol **SIMPAN** di form "Tambah/Edit Jadwal": mengirim data baru langsung
  ke Firebase Realtime Database (path `jadwal_pompa` atau `jadwal_pembersih`).
- Tombol **hapus** (ikon tempat sampah) di tabel jadwal: menghapus data
  langsung dari Firebase.
- **RIWAYAT POMPA AKTIF** & **RIWAYAT PEMBERSIH AKTIF**: dibaca realtime dari
  Firebase (path `riwayat_pompa` / `riwayat_pembersih`). Data riwayat ini
  diasumsikan ditulis oleh perangkat/alat (mis. ESP32/mikrokontroler) setiap
  kali pompa/pembersih selesai aktif — aplikasi hanya menampilkannya.

Struktur data di Firebase:
```
hybrid-energy-7e9ea-default-rtdb
├── jadwal_pompa
│     └── <pushId>: { "tanggal": "25 Mei 2025", "mulai": "06:00", "selesai": "08:00" }
├── jadwal_pembersih
│     └── <pushId>: { "tanggal": "25 Mei 2025", "mulai": "10:00" }   (tanpa "selesai")
├── riwayat_pompa
│     └── <pushId>: { "tanggal": "25 Mei 2025", "mulai": "07:30", "selesai": "09:15" }
└── riwayat_pembersih
      └── <pushId>: { "tanggal": "25 Mei 2025", "mulai": "10:00", "selesai": "10:20" }
```

URL Realtime Database sudah diisi di
`lib/services/firebase_service.dart` (konstanta `databaseUrl`):
```
https://hybrid-energy-7e9ea-default-rtdb.asia-southeast1.firebasedatabase.app
```

## Langkah setup (WAJIB dilakukan sebelum `flutter run`)

`lib/firebase_options.dart` di project ini masih **placeholder** — isinya
sengaja dibuat supaya kode bisa dibaca, tapi belum berisi API key asli. File
ini HARUS digenerate ulang oleh `flutterfire configure` agar aplikasi bisa
konek ke project Firebase Anda (`hybrid-energy-7e9ea`).

```bash
# 1) Install tools (sekali saja di komputer Anda)
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli

# 2) Di dalam folder hasil extract zip ini:
flutter create .          # membuat folder android/ios (wajib, sekali saja)
flutter pub get

# 3) Hubungkan ke project Firebase (otomatis timpa lib/firebase_options.dart)
flutterfire configure
#   -> pilih project: hybrid-energy-7e9ea
#   -> pilih platform: android, ios (sesuai kebutuhan)

# 4) Jalankan
flutter run
```

## Firebase Rules

Karena masih tahap belajar/testing, pastikan Rules Realtime Database Anda
mengizinkan baca-tulis (test mode), contoh:
```json
{
  "rules": {
    ".read": true,
    ".write": true
  }
}
```
⚠️ Rules ini terbuka untuk publik — cocok untuk development, tapi **jangan
dipakai di aplikasi production**. Sebelum rilis, tambahkan Firebase
Authentication dan ubah Rules agar hanya user yang login yang bisa
baca/tulis.

## Struktur folder
```
assets/images/logo.png                 # Logo aplikasi (ganti sesuai kebutuhan)
lib/
  main.dart                            # Entry point, init Firebase, top bar, tema
  firebase_options.dart                # PLACEHOLDER — akan ditimpa flutterfire configure
  services/firebase_service.dart       # Semua logika baca/tulis/listener Firebase
  theme/app_theme.dart                 # Palet warna dark & light + ThemeData
  models/schedule_models.dart          # Model JadwalItem & HistoryItem + fromMap/toMap
  widgets/common_widgets.dart          # Widget reusable (GlobalTopBar, card, ring chart, dll)
  screens/dashboard_screen.dart        # Halaman Dashboard
  screens/history_jadwal_screen.dart   # Halaman History & Jadwal (realtime Firebase)
```

## Catatan
- Data pada **Dashboard** (Turbine, Solar Panel, Baterai, dst) masih dummy —
  belum disambungkan ke Firebase karena belum diminta. Kalau nanti mau
  disambungkan juga (misalnya perangkat IoT mengirim data sensor ke Firebase
  secara berkala), beri tahu saya, strukturnya bisa dibuat serupa dengan
  Jadwal/Riwayat (StreamBuilder + `.onValue`).
- Tombol hapus pada tabel Jadwal memunculkan dialog konfirmasi dulu sebelum
  data dihapus dari Firebase.
- Kalau `flutterfire configure` gagal mendeteksi Realtime Database secara
  otomatis, URL database sudah di-hardcode di `firebase_service.dart` jadi
  tetap akan terhubung dengan benar ke region `asia-southeast1`.