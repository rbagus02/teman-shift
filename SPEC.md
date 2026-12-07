# SPEC.md — Aplikasi Jadwal Shift Offline (Android)

> **Status Dokumen:** FINAL / LOCKED (Rev. 6)  
> **App Version:** 1.5.0+6  
> **Target Platform:** Android 15 (API 35) & Android 16 (API 36)  
> **Framework:** Flutter (Material 3)  
> **Metode Pengujian:** Android Emulator / Physical Device (Manual System Clock & UI Verification)

---

## 1. System Context & Constraints (Batasan Sistem)

1. **100% Offline & Standalone:**
   - Aplikasi berjalan sepenuhnya secara lokal di perangkat tanpa koneksi internet, tanpa server/API eksternal, dan tanpa izin `INTERNET` di `AndroidManifest.xml`.
   - Tidak ada layanan latar belakang (*background service*), *alarm*, atau notifikasi push/lokal.
2. **Penyimpanan Lokal Minimalis:**
   - Data disimpan secara lokal menggunakan `shared_preferences` atau file JSON lokal (`path_provider`).
   - Tidak menyimpan riwayat jadwal bulan-bulan sebelumnya. Maksimal hanya menyimpan **2 slot jadwal** (`active_schedule` dan `upcoming_schedule`).
3. **Ruang Lingkup Fitur (Out-of-Scope / Dilarang Dibuat):**
   - **TIDAK ADA** fitur edit manual per tanggal atau tukar shift (*shift swap*).
   - **TIDAK ADA** fitur pencarian jadwal milik rekan tertentu.
   - **TIDAK ADA** tombol/UI simulasi tanggal & jam (*debug time-travel*) di dalam aplikasi; waktu default selalu membaca `DateTime.now()` dari sistem perangkat.
   - **TIDAK ADA** animasi berat, *shader*, atau *library* grafis pihak ketiga. Gunakan komponen standar Material 3 agar ringan dan instan.
4. **Kompatibilitas Layar & Skalabilitas Dinamis:**
   - Wajib menerapkan `SafeArea` dan dukungan *edge-to-edge* (standar Android 15/16) agar konten tidak tertutup *status bar* atau *navigation gesture bar*.
   - Tata letak harus responsif terhadap berbagai rasio aspek layar HP (misal `19.5:9`, `20:9`) dan perubahan ukuran *font* sistem (*text scale factor*) tanpa error *overflow*.
   - **Jumlah Personil & Tanggal Tanpa Batas Tetap:** Aplikasi tidak boleh mengunci jumlah personil maupun jumlah hari secara statis (*hardcoded*). UI dan struktur data harus menangani `1..N` personil dan jumlah kolom tanggal yang bervariasi (`28`, `29`, `30`, `31`, atau jumlah kolom lain sesuai hasil *paste*).

---

## 2. Domain Rules & Time Logic (Aturan Bisnis & Waktu)

### A. Aturan Cutoff Jam 07:00 Pagi
Aplikasi menentukan **Tanggal Efektif Bawaan (`baseEffectiveDate`)** berdasarkan jam sistem (`now = DateTime.now()`):
- Jika `now.hour < 7` (pukul `00:00:00` s.d. `06:59:59`):  
  `baseEffectiveDate = DateTime(now.year, now.month, now.day).subtract(Duration(days: 1))` *(membaca jadwal kemarin / H-1)*.
- Jika `now.hour >= 7` (pukul `07:00:00` s.d. `23:59:59`):  
  `baseEffectiveDate = DateTime(now.year, now.month, now.day)` *(membaca jadwal hari ini / H)*.

### B. Penentuan Target Bulan Saat Input Jadwal (Dinamis H-3)
Saat pengguna melakukan *paste* jadwal pada tanggal kalender `now`:
- Hitung jumlah hari pada bulan berjalan: `daysInCurrentMonth = DateUtils.getDaysInMonth(now.year, now.month)` (bernilai `28`, `29`, `30`, atau `31`).
- Hitung batas mulai antrean bulan depan: `thresholdDay = daysInCurrentMonth - 3`.
  - **Jika `now.day <= thresholdDay`:**  
    Data dianggap sebagai jadwal **Bulan Berjalan** (`year: now.year, month: now.month`) dan langsung **menimpa `active_schedule`**.
  - **Jika `now.day > thresholdDay` (3 hari terakhir bulan berjalan):**  
    Data dianggap sebagai jadwal **Bulan Berikutnya** (`nextMonth = DateTime(now.year, now.month + 1, 1)`) dan disimpan ke **`upcoming_schedule`**, sementara `active_schedule` tetap dipertahankan.

### C. Transisi Otomatis Pergantian Bulan
- Pada tanggal 1 bulan baru pukul `00:00` s.d. `06:59`, `baseEffectiveDate` masih menunjuk hari terakhir bulan sebelumnya -> aplikasi tetap membaca `active_schedule` (bulan lama).
- Tepat pada tanggal 1 bulan baru pukul `07:00` (`baseEffectiveDate.day == 1` dan `baseEffectiveDate` cocok dengan tahun & bulan milik `upcoming_schedule`):
  1. `upcoming_schedule` otomatis dipromosikan menjadi `active_schedule`.
  2. Slot `upcoming_schedule` dikosongkan.

### D. Navigasi Tanggal Harian & Kalender Bulan Aktif
- Saat aplikasi pertama kali dibuka, `displayedDate` otomatis berada pada `baseEffectiveDate` (offset `0`).
- **Navigasi Geser Harian (Tombol Panah Kiri / Kanan):**
  - **Batas Bawah (Panah Kiri):** Berhenti dan dinonaktifkan (*disabled*) saat `displayedDate.day == 1` (tanggal 1 bulan aktif).
  - **Batas Atas (Panah Kanan):** Berhenti dan dinonaktifkan (*disabled*) saat `displayedDate.day == active_schedule.daysInMonth` (tanggal terakhir bulan aktif, misal 28/29/30/31).
- **Navigasi Kalender Bulan Aktif (Zona 2):**
  - Mengetuk area teks tanggal (berikon kalender) di Zona 2 akan membuka *modal bottom sheet* **Kalender Bulan Aktif** (`active_schedule` saja; tidak menampilkan bulan lalu maupun `upcoming_schedule`).
  - Kalender menampilkan grid hari (`Sen` s.d. `Min`) untuk tanggal `1` hingga `active_schedule.daysInMonth`, di mana setiap sel tanggal memuat **angka tanggal** sekaligus **kode shift ringkas milik pengguna aktif** pada tanggal tersebut (`P1`, `P1A`, `R`, `P2`, `P3`, `L`, `C`, dll.).
  - Mengetuk salah satu tanggal di kalender langsung mengubah `displayedDate` ke tanggal tersebut dan menutup kalender.
- **Kembali ke Hari Ini:**
  - Saat `displayedDate` sedang digeser menjauhi `baseEffectiveDate` (`offset != 0`), tersedia pintasan cepat **"Kembali ke Hari Ini"** untuk langsung mengembalikan tampilan ke `baseEffectiveDate`.
  - Seluruh kalkulasi di layar (kode shift pengguna, daftar rekan satu shift, dropdown shift sebelum/sesudah, serta dropdown jadwal rekan saat libur) otomatis mengikuti `displayedDate` yang sedang dipilih.

### E. Aturan Pencocokan Kode Shift, `P1A` (Annex) & Daftar Rekan Satu Shift
Kode jadwal dinormalisasi ke huruf kapital (`trim().toUpperCase()`). Kode **`P1`**, **`P1A`**, dan **`R`** tergabung dalam kelompok shift pagi yang sama. Perilaku tampilan berdasarkan kode milik pengguna aktif pada `displayedDate.day` (hari ke-$D$):

| Kode Pengguna | Status yang Ditampilkan | Tampilan di Kalender | Daftar Rekan Satu Shift yang Ditampilkan |
| :--- | :--- | :--- | :--- |
| **`P1`** | `Shift P1` | `P1` | Semua rekan lain yang berkode **`P1`, `P1A`, ATAU `R`** pada hari ke-$D$ |
| **`P1A`** | `Shift P1 (Annex)` | `P1A` | Semua rekan lain yang berkode **`P1`, `P1A`, ATAU `R`** pada hari ke-$D$ |
| **`R`** | `Reguler (R)` | `R` | Semua rekan lain yang berkode **`P1`, `P1A`, ATAU `R`** pada hari ke-$D$ |
| **`P2`** | `Shift P2` | `P2` | Semua rekan lain yang berkode **`P2`** pada hari ke-$D$ |
| **`P3`** | `Shift P3` | `P3` | Semua rekan lain yang berkode **`P3`** pada hari ke-$D$ |
| **`L`** | **"Anda Libur"** | `L` | Tidak ada rekan satu shift; menampilkan **3 dropdown tertutup** untuk melihat jadwal rekan pada **`Shift P1 / R`**, **`Shift P2`**, dan **`Shift P3`** di hari ke-$D$ |
| **`C`** | **"Anda Cuti"** | `C` | **Kosong** (tidak menampilkan daftar rekan maupun dropdown shift) |
| **Kode Lain (misal `S`, `I`, `DL`)** | Status `Shift [KODE]` | `[KODE]` | Semua rekan lain yang berkode sama persis (`[KODE]`) pada hari ke-$D$ |
| **Kosong (`""`)** | **"Jadwal Tidak Tersedia"** | `-` | **Kosong** (tidak menampilkan daftar rekan) |

- **Format Penamaan Rekan `P1A`:** Setiap rekan kerja yang pada hari tersebut memiliki kode **`P1A`** wajib ditampilkan dengan akhiran **` (Annex)`** setelah namanya (contoh: `Budi Santoso (Annex)`). Aturan penamaan ini berlaku baik pada daftar *Rekan Satu Shift*, *Dropdown Shift Sebelum/Sesudah*, maupun *Dropdown Jadwal Rekan Saat Libur*.
- **Pengecualian Diri Sendiri:** Nama pengguna aktif **tidak boleh** muncul di dalam daftar rekan satu shift.
- **Sisa Hari Akhir Bulan:** Jika bulan target memiliki 28, 29, atau 30 hari sementara data yang tersimpan memiliki 31 kolom, kolom tanggal di atas jumlah hari bulan tersebut diabaikan.

### F. Aturan Pekerja Shift Sebelum & Sesudah Pengguna Aktif
Siklus rotasi shift harian berurutan dari **`P1` / `P1A` / `R` $\rightarrow$ `P2` $\rightarrow$ `P3` $\rightarrow$ `P1` / `P1A` / `R` hari berikutnya**. Fitur ini aktif apabila kode pengguna pada `displayedDate` (hari ke-$D$) adalah shift kerja (`P1`, `P1A`, `R`, `P2`, atau `P3`):

| Kode Pengguna (Hari ke-$D$) | Pekerja Shift Sebelumnya (Dropdown Atas) | Pekerja Shift Setelahnya (Dropdown Bawah) |
| :--- | :--- | :--- |
| **`P1`**, **`P1A`**, atau **`R`** | Personil berkode **`P3`** pada **Hari ke-$(D - 1)$** *(kemarin)* | Personil berkode **`P2`** pada **Hari ke-$D$** *(hari yang dipilih)* |
| **`P2`** | Personil berkode **`P1`, `P1A`, atau `R`** pada **Hari ke-$D$** *(hari yang dipilih)* | Personil berkode **`P3`** pada **Hari ke-$D$** *(hari yang dipilih)* |
| **`P3`** | Personil berkode **`P2`** pada **Hari ke-$D$** *(hari yang dipilih)* | Personil berkode **`P1`, `P1A`, atau `R`** pada **Hari ke-$(D + 1)$** *(besok)* |

**Aturan Batas Bulan (Edge Cases Lintas Tanggal):**
- **Jika pengguna `P1`/`P1A`/`R` pada Tanggal 1 ($D = 1$):** Data hari ke-$(D - 1)$ berada di bulan sebelumnya yang tidak disimpan di aplikasi -> tampilkan pesan informatif di dalam dropdown: *"Data jadwal bulan sebelumnya tidak tersedia"*.
- **Jika pengguna `P3` pada Hari Terakhir Bulan ($D = \text{daysInMonth}$):** Data hari ke-$(D + 1)$ adalah tanggal 1 bulan berikutnya. Jika `upcoming_schedule` tersedia, ambil data tanggal 1 dari `upcoming_schedule`; jika belum tersedia (`null`), tampilkan pesan informatif di dalam dropdown: *"Jadwal bulan berikutnya belum tersedia"*.

---

## 3. Data & Parser Specification (Format Input, Validasi & Skema JSON)

### A. Format Input Copy-Paste Excel Online
Teks berasal dari salinan tabel Excel online (baris dipisahkan `\n` atau `\r\n`, kolom dipisahkan `\t`). Jumlah baris (personil) dan kolom (hari) bersifat dinamis:
```text
Budi Santoso	L	L	P3	L	L	P1	P3	L	L	P1A	P3	L	L	P1	P2	P3	P3	L	L	P1	P1A	P1A	P2	P3	L	L	C	C	C	C	L
Andi Pratama	L	L	P2	L	P2	L	P2	L	L	P1A	P1	P1	P3	L	L	P1A	P1	P3	L	L	P1	P1A	P2	L	P1	P3	L	L	P2	P2	P2
Citra Lestari	P1	P2	L	L	L	P2	P2	P2	P2	L	L	P2	P2	P2	P2	P2	L	L	L	L	L	P2	P2	P2	P2	L	L	L	P1	P1	P1				
```

### B. Aturan Pembersihan & Validasi Parser Lanjutan
1. **Sanitasi Baris & Deteksi Header:**
   - Pecah teks berdasarkan newline (`\r?\n`).
   - Abaikan baris yang benar-benar kosong (`line.trim().isEmpty`).
   - Pada setiap baris, hapus karakter `\t` dan spasi berlebih **hanya di ujung kanan baris** (`replaceAll(RegExp(r'[\t\s]+$'), '')`), agar sel kosong tambahan di kanan (seperti pada baris `Citra Lestari`) tidak terbaca sebagai kolom tanggal tambahan.
   - **Abaikan Baris Header Tanggal (jika ikut tersalin):** Jika kolom indeks `0` kosong atau bernilai `"NAMA"` / `"NAME"` (case-insensitive) DAN kolom indeks `1` bernilai `"1"`, lewati baris tersebut.
2. **Ekstraksi & Normalisasi Jumlah Kolom Dinamis:**
   - Pecah setiap baris valid dengan delimiter `\t`.
   - Indeks `0`: `name` (di-trim). Jika `name.isEmpty`, tolak baris atau anggap format tidak valid.
   - Indeks `1..N`: `shifts` (list kode tanggal 1 sampai N, masing-masing di-trim dan di-uppercase).
   - **Validasi Format Minimal:** Jika setelah pembersihan tidak ditemukan satu pun baris personil yang valid, atau baris memiliki kurang dari `2` kolom (tidak ada kode shift sama sekali, misalnya user tidak sengaja menyalin link/chat biasa tanpa tab), tolak seluruh input dengan pesan error *"Format tabel jadwal tidak valid"* tanpa menghapus jadwal lama.
   - **Normalisasi Kolom Antar-Baris:** Hitung jumlah kolom shift terbanyak (`maxShiftCols`) di antara seluruh baris personil yang diparsing. Jika ada baris personil yang kolom akhirnya terpotong karena sel ujung kanannya kosong di Excel, tambahkan string kosong `""` di akhir list `shifts` baris tersebut hingga panjangnya sama dengan `maxShiftCols`.
3. **Konfirmasi Ketidaksesuaian Jumlah Hari Bulan:**
   - Hitung `expectedDays = DateUtils.getDaysInMonth(targetYear, targetMonth)` (bernilai `28`, `29`, `30`, atau `31`).
   - Bandingkan `maxShiftCols` dengan `expectedDays`:
   - Jika `maxShiftCols != expectedDays` (contoh: bulan target memiliki `31` hari, namun data yang ditempel hanya berisi `30` kolom tanggal):
     - Tampilkan **Dialog Konfirmasi** kepada pengguna:  
       *"Bulan [Nama Bulan Tahun] memiliki [31] hari, namun data yang Anda tempel berisi [30] hari. Apakah Anda tetap ingin menyimpan data ini?"*
     - Pilihan tombol: **Batal** (batalkan penyimpanan, pertahankan data lama) dan **Tetap Simpan** (lanjut simpan data).

### C. Struktur Skema JSON Lokal
Seluruh state aplikasi disimpan dalam penyimpanan lokal (misalnya key `"app_state"` di `SharedPreferences` berupa string JSON ter-encode):

```json
{
  "selected_user_name": "Andi Pratama",
  "active_schedule": {
    "year": 2026,
    "month": 12,
    "records": [
      {
        "name": "Budi Santoso",
        "shifts": ["L", "L", "P3", "L", "L", "P1", "P3", "L", "L", "P1A", "P3", "L", "L", "P1", "P2", "P3", "P3", "L", "L", "P1", "P1A", "P1A", "P2", "P3", "L", "L", "C", "C", "C", "C", "L"]
      },
      {
        "name": "Andi Pratama",
        "shifts": ["L", "L", "P2", "L", "P2", "L", "P2", "L", "L", "P1A", "P1", "P1", "P3", "L", "L", "P1A", "P1", "P3", "L", "L", "P1", "P1A", "P2", "L", "P1", "P3", "L", "L", "P2", "P2", "P2"]
      }
    ]
  },
  "upcoming_schedule": {
    "year": 2027,
    "month": 1,
    "records": []
  }
}
```
*Catatan Skema:* `selected_user_name`, `active_schedule`, dan `upcoming_schedule` bertipe *nullable* (`null` saat aplikasi pertama kali dibuka sebelum ada data). Panjang array `records` dan `shifts` bersifat dinamis.

---

## 4. UI/UX Wireframe & State Specification

### A. Layout Layar Utama (3 Zona Vertikal)
1. **Zona 1 — Header Identitas & Aksi (Top Section):**
   - Menampilkan label kecil *"Pengguna Aktif"* dan nama pengguna saat ini (misal: **Andi Pratama**) dengan `maxLines: 2` dan `overflow: TextOverflow.ellipsis`.
   - Dua tombol aksi yang mudah dijangkau:
     - **Ganti Pengguna:** Membuka *modal bottom sheet* / dialog daftar seluruh personil dari `active_schedule` (dilengkapi kolom filter/pencarian teks untuk mempercepat pemilihan nama).
     - **Update Jadwal:** Membuka halaman/dialog input untuk menempel jadwal baru.
   - **Banner Antrean (Kondisional):** Jika `upcoming_schedule != null`, tampilkan *banner* ringkas di bawah header:  
     *"Jadwal bulan berikutnya ([Bulan Tahun]) tersimpan — aktif otomatis tgl 1 pukul 07:00"*.
2. **Zona 2 — Kartu Tanggal, Navigasi Hari, Kalender & Status Shift (Middle Section):**
   - Baris navigasi tanggal yang memuat:
     - **Tombol Panah Kiri (`<`):** Menggeser tanggal ke hari sebelumnya (`-1`), nonaktif saat tanggal `1`.
     - **Area Tanggal Interaktif (`displayedDate`):** Menampilkan teks tanggal (contoh *Sabtu, 5 Desember 2026*) disertai ikon kalender kecil. Ketika diketuk, membuka *modal bottom sheet* **Kalender Bulan Aktif** yang menampilkan grid seluruh tanggal bulan ini beserta kode shift ringkas pengguna di tiap kotak tanggal (`P1`, `P1A`, `R`, `P2`, `P3`, `L`, `C`).
     - **Tombol Panah Kanan (`>`):** Menggeser tanggal ke hari berikutnya (`+1`), nonaktif saat tanggal terakhir bulan aktif.
   - Keterangan kontekstual:
     - Jika sedang berada pada tanggal bawaan (`offset == 0`) dan `now.hour < 7`, tampilkan keterangan kecil: *"Menampilkan jadwal kemarin (pergantian shift pukul 07:00)"*.
     - Jika sedang menelusuri tanggal lain (`offset != 0`), tampilkan tombol/tautan ringkas **"Kembali ke Hari Ini"** untuk kembali ke tanggal efektif saat ini.
   - Menampilkan indikator/badge besar kode shift pengguna pada tanggal tersebut (`Shift P1`, `Shift P1 (Annex)`, `Reguler (R)`, `Shift P2`, `Shift P3`, `Libur`, atau `Cuti`).
3. **Zona 3 — Area Rekan Satu Shift & Dropdown Jadwal (Bottom Section):**
   - **Kondisi Masuk Kerja (`P1`, `P1A`, `R`, `P2`, `P3`):** Seluruh konten di Zona 3 dibungkus dalam satu area *scrollable* (`ListView` / `SingleChildScrollView`) dengan urutan vertikal wajib sebagai berikut:
     1. **Dropdown / Accordion Atas (Tertutup secara default):**  
        Tombol/kartu lipat (`ExpansionTile`, `initiallyExpanded: false`) berlabel *"Lihat Shift Sebelumnya ([Kode Shift Sebelumnya])"*. Saat diketuk/dibuka, menampilkan daftar nama personil yang bertugas pada shift sebelum pengguna (sesuai aturan Bagian 2.F).
     2. **Header & Daftar Rekan Satu Shift:**  
        Teks judul *"Rekan Satu Shift ([Jumlah] orang)"*, diikuti daftar nama rekan satu shift (tanpa nama pengguna aktif; rekan berkode `P1A` diberi akhiran ` (Annex)`). Jika pengguna masuk sendirian tanpa rekan lain, tampilkan pesan *"Tidak ada rekan lain pada shift ini"*.
     3. **Dropdown / Accordion Bawah (Tertutup secara default):**  
        Tombol/kartu lipat (`ExpansionTile`, `initiallyExpanded: false`) berlabel *"Lihat Shift Setelahnya ([Kode Shift Setelahnya])"* yang berada tepat di bawah daftar rekan satu shift. Saat diketuk/dibuka, menampilkan daftar nama personil yang bertugas pada shift setelah pengguna (sesuai aturan Bagian 2.F).
   - **Kondisi Libur (`L`):**
     - Menampilkan kartu **"Anda Libur"** diikuti subjudul *"Jadwal Rekan Hari Ini"* dan **3 dropdown tertutup (`ExpansionTile`, `initiallyExpanded: false`)** secara vertikal untuk hari ke-$D$:
       1. *"Lihat Jadwal Shift P1 / R"* (menampilkan daftar `P1`, `P1A` dengan akhiran `(Annex)`, dan `R`).
       2. *"Lihat Jadwal Shift P2"* (menampilkan daftar `P2`).
       3. *"Lihat Jadwal Shift P3"* (menampilkan daftar `P3`).
   - **Kondisi Cuti (`C`):**
     - Tampilkan kartu terpusat bertuliskan **"Anda Cuti"** tanpa daftar rekan kerja maupun dropdown shift.

### B. Alur Dialog / Halaman Paste Jadwal
- Menyediakan tombol utama **Tempel dari Clipboard** (membaca `Clipboard.getData(Clipboard.kTextPlain)`) serta opsi kotak teks (*TextField* multiline) sebagai cadangan jika pengguna ingin menempel manual.
- Setelah tombol proses ditekan:
  1. Jalankan parser & validasi (Bagian 3.B).
  2. Jika jumlah hari berbeda dari kalender bulan target, tampilkan dialog konfirmasi.
  3. Simpan ke `active_schedule` (jika `now.day <= thresholdDay`) atau `upcoming_schedule` (jika `now.day > thresholdDay`), lalu tampilkan *SnackBar* konfirmasi penyimpanan.

### C. State Khusus (Empty State & Edge Cases)
- **First Run (Database Kosong / `active_schedule == null`):**
  - Langsung tampilkan layar **Input Jadwal** (Empty State) dengan penjelasan singkat dan tombol utama **Tempel Jadwal dari Clipboard**.
  - Setelah jadwal pertama kali tersimpan, otomatis munculkan pemilih identitas pengguna (*"Siapa nama Anda di jadwal ini?"*).
- **Nama Pengguna Tidak Ditemukan Setelah Update:**
  - Jika jadwal baru berhasil disimpan namun `selected_user_name` tidak ditemukan di daftar `records` baru, otomatis tampilkan dialog untuk memilih ulang identitas pengguna.
- **Bulan Sudah Berganti Namun Jadwal Baru Belum Diinput:**
  - Jika `active_schedule` memiliki `year`/`month` yang lebih lama dari `baseEffectiveDate` (dan `upcoming_schedule == null`), tampilkan kartu pemberitahuan di layar utama: *"Jadwal untuk bulan [Bulan Tahun Efektif] belum diinput"* beserta tombol **Update Jadwal**.

---

## 5. QA Acceptance Criteria (Skenario Pengujian Wajib)

| ID | Skenario Uji | Langkah Pengujian | Hasil yang Diharapkan |
| :--- | :--- | :--- | :--- |
| **QA-01** | **Input Pertama Kali & Sanitasi Dinamis** | Paste sampel dengan jumlah personil acak (misal 15 atau 38 baris, termasuk trailing tabs) saat database kosong. | Aplikasi membaca seluruh personil dan kolom tanggal secara dinamis tanpa error, lalu meminta user memilih namanya sendiri. |
| **QA-02** | **Aturan Cutoff Jam 07:00** | Set jam perangkat ke tanggal 5 pukul `06:59`, lalu ubah ke `07:00`. | Pada `06:59` aplikasi menampilkan jadwal tanggal 4. Pada `07:00` aplikasi berubah menampilkan jadwal tanggal 5. |
| **QA-03** | **Penggabungan `P1`, `P1A` (Annex), dan `R`** | Pilih user berkode `P1A` pada tanggal 10 (misal *Budi Santoso*), lalu uji juga user berkode `P1` dan `R` pada tanggal yang sama. | Ketiganya saling menampilkan seluruh rekan berkode `P1`, `P1A`, dan `R`. User aktif `P1A` tampil berstatus **"Shift P1 (Annex)"** (dan `P1A` di kalender), sedangkan rekan berkode `P1A` tampil dengan akhiran **` (Annex)`** setelah namanya. |
| **QA-04** | **Status `L` (dengan Dropdown P1/P2/P3) dan `C`** | Pilih user yang pada tanggal efektif memiliki kode `L`, ketuk masing-masing dropdown shift, lalu uji tanggal dengan kode `C`. | Pada `L`, layar menampilkan **"Anda Libur"** disertai 3 dropdown tertutup (`Shift P1 / R`, `Shift P2`, `Shift P3`) yang menampilkan rekan bertugas hari itu saat diketuk. Pada `C`, layar menampilkan **"Anda Cuti"** tanpa dropdown. |
| **QA-05** | **Input H-3 vs Tanggal 1–27 (Dinamis)** | Set tanggal perangkat ke `29 Desember` (31 hari -> H-3) lalu paste jadwal baru. Ulangi tes pada `26 Februari` (28 hari -> H-3). | Data masuk ke `upcoming_schedule`, banner antrean muncul, dan jadwal bulan berjalan tetap tampil hingga tgl 1 pukul `07:00`. |
| **QA-06** | **Transisi Dini Hari Tanggal 1** | Dengan `upcoming_schedule` terisi untuk Januari, set jam perangkat ke `1 Januari pukul 02:00`, lalu ubah ke `07:00`. | Pada `02:00` masih membaca `31 Desember` dari jadwal lama. Pada `07:00` otomatis mempromosikan jadwal Januari dan membaca `1 Januari`. |
| **QA-07** | **Konfirmasi Jumlah Hari Tidak Cocok** | Pada bulan 31 hari, paste data jadwal yang hanya memiliki 30 kolom tanggal. | Muncul dialog konfirmasi ketidaksesuaian jumlah hari (31 vs 30) dengan opsi **Batal** dan **Tetap Simpan**. |
| **QA-08** | **Paste Teks Acak (Invalid Input)** | Salin teks biasa (bukan tabel jadwal) lalu tekan **Tempel dari Clipboard**. | Aplikasi menampilkan pesan format tidak valid dan **tidak menghapus** jadwal aktif yang sudah tersimpan. |
| **QA-09** | **Dropdown Shift Sebelum & Sesudah (Intra-Hari)** | Pilih user dengan jadwal `P2` pada tanggal 10. Periksa kondisi awal UI, lalu ketuk dropdown atas dan dropdown bawah. | Awalnya kedua dropdown tertutup. Dropdown atas (di atas teks *"Rekan Satu Shift"*) menampilkan daftar `P1`, `P1A (Annex)`, & `R` tgl 10; dropdown bawah menampilkan daftar `P3` tgl 10. |
| **QA-10** | **Dropdown Shift Lintas Hari & Batas Bulan** | Uji user berkode `P1`/`P1A` pada tanggal 10 dan tanggal 1; uji juga user berkode `P3` pada tanggal 10 dan tanggal terakhir bulan. | Pada tgl 10, `P1`/`P1A` menampilkan `P3` tgl 9 (atas) dan `P2` tgl 10 (bawah); pada tgl 1, dropdown atas menampilkan pesan data bulan lalu tidak tersedia. Pada tgl 10, `P3` menampilkan `P2` tgl 10 (atas) dan `P1`, `P1A (Annex)`, & `R` tgl 11 (bawah). |
| **QA-11** | **Navigasi Panah Kiri / Kanan & Batas Bulan** | Pada tanggal 5, tekan tombol panah kiri berulang kali sampai tanggal 1, lalu tekan panah kanan berulang kali sampai akhir bulan (misal tgl 31), lalu tekan tombol kembali ke hari ini. | Tanggal, kode shift, daftar rekan, dan dropdown shift berubah mengikuti tanggal yang dipilih. Panah kiri nonaktif di tgl 1, panah kanan nonaktif di tanggal terakhir bulan, dan tombol *Kembali ke Hari Ini* mengembalikan layar ke tgl 5. |
| **QA-12** | **Navigasi Kalender Bulan Aktif (Zona 2)** | Ketuk teks tanggal/ikon kalender di Zona 2, amati tampilan tiap kotak tanggal, lalu pilih salah satu tanggal (misal tgl 25). | Muncul kalender bulan aktif saja di mana setiap kotak menampilkan angka tanggal dan kode shift pengguna (termasuk `P1A`). Saat tgl 25 diketuk, kalender tertutup dan layar utama langsung menampilkan jadwal tgl 25 beserta tombol *Kembali ke Hari Ini*. |

<!-- END OF SPEC.md -->