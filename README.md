# Teman Shift 📅

**Teman Shift** adalah aplikasi Android mandiri (*standalone*) dan **100% offline** yang dirancang untuk mempermudah pengecekan jadwal shift kerja harian maupun bulanan langsung dari data tabel Excel. 

Aplikasi ini dibuat ringan, cepat, bebas iklan, dan tidak memerlukan koneksi internet maupun akun/login sama sekali.

---

## ✨ Fitur Utama

- **100% Offline & Privat:** Seluruh data jadwal disimpan secara lokal di perangkat HP Anda. Tidak ada data yang dikirim ke server mana pun.
- **Input Instan dari Excel (Copy-Paste):** Cukup salin (*copy*) tabel jadwal dari Excel Online/spreadsheet lalu tempel (*paste*) di aplikasi—otomatis mendeteksi daftar personil dan jumlah hari dalam sebulan.
- **Aturan Cutoff Otomatis Pukul 07:00:** Sebelum jam 07:00 pagi, aplikasi otomatis menampilkan jadwal shift hari sebelumnya (H-1), dan tepat pukul 07:00 berganti ke jadwal hari berjalan (H).
- **Cek Rekan Satu Shift & Lintas Shift:**
  - Menampilkan daftar rekan kerja yang masuk pada shift yang sama (termasuk penggabungan jadwal pagi `P1`, `P1A (Annex)`, dan Reguler `R`).
  - Dilengkapi dropdown lipat untuk melihat siapa yang bertugas pada **shift sebelumnya** dan **shift setelahnya** (termasuk lintas hari).
  - Saat jadwal **Libur (`L`)**, tersedia dropdown khusus untuk tetap bisa mengecek siapa saja rekan yang bertugas pada `Shift P1 / R`, `Shift P2`, dan `Shift P3` hari itu.
- **Navigasi Harian & Kalender Bulanan:**
  - Geser jadwal maju/mundur per hari dengan tombol panah kiri/kanan.
  - Ketuk tanggal untuk membuka tampilan **Kalender Bulanan** lengkap beserta kode shift Anda di setiap tanggal.
- **Antrean Jadwal Bulan Depan (H-3):** Input jadwal baru pada 3 hari terakhir di akhir bulan akan otomatis masuk ke antrean dan aktif secara otomatis pada tanggal 1 pukul 07:00.

---

## 📱 Cara Penggunaan Singkat

1. **Salin Jadwal dari Excel:** Blok dan salin baris nama personil beserta kode shift tanggal `1` s.d. akhir bulan dari tabel Excel Anda.
2. **Tempel ke Aplikasi:** Buka **Teman Shift**, ketuk **Tempel Jadwal dari Clipboard** (atau tombol **Update Jadwal**).
3. **Pilih Nama Anda:** Pilih nama Anda dari daftar personil yang muncul.
4. **Selesai!** Layar utama akan langsung menampilkan status shift Anda hari ini, daftar rekan satu shift, serta navigasi kalender bulanan.

---

## 🛠️ Teknologi & Spesifikasi

- **Framework:** Flutter (Material 3)
- **Target Sistem:** Android (mendukung tampilan *edge-to-edge* Android 15 & 16, serta mode terang/gelap otomatis mengikuti sistem)
- **Penyimpanan Data:** Penyimpanan lokal perangkat (`SharedPreferences` / JSON)
- **Versi Saat Ini:** `1.5.0+6`
- **Spesifikasi Teknis Lengkap:** Lihat dokumen [`SPEC.md`](./SPEC.md) untuk rincian aturan bisnis, format parser, dan skenario pengujian.

---

## 🚀 Cara Build dari Kode Sumber (Untuk Developer)

Pastikan Flutter SDK sudah terpasang di komputer Anda, lalu jalankan perintah berikut di terminal:

```bash
# 1. Unduh dependensi proyek
flutter pub get

# 2. Cetak file installer APK (Release)
flutter build apk --release

# 3. Pasang ke perangkat Android yang terhubung via ADB / Wireless Debugging
adb install -r build/app/outputs/flutter-apk/app-release.apk
```