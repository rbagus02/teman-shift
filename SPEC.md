# SPEC.md — Aplikasi Jadwal Shift Offline (Android)

> **Status Dokumen:** FINAL / LOCKED (Rev. 4)
> **App Version:** 1.3.0+4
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
  - Kalender menampilkan grid hari (`Sen` s.d. `Min`) untuk tanggal `1` hingga `active_schedule.daysInMonth`, di mana setiap sel tanggal memuat **angka tanggal** sekaligus **kode shift milik pengguna aktif** pada tanggal tersebut (`P1`, `R`, `P2`, `P3`, `L`, `C`, dll.).
  - Mengetuk salah satu tanggal di kalender langsung mengubah `displayedDate` ke tanggal tersebut dan menutup kalender.
- **Kembali ke Hari Ini:**
  - Saat `displayedDate` sedang digeser menjauhi `baseEffectiveDate` (`offset != 0`), tersedia pintasan cepat **"Kembali ke Hari Ini"** untuk langsung mengembalikan tampilan ke `baseEffectiveDate`.
  - Seluruh kalkulasi di layar (kode shift pengguna, daftar rekan satu shift, serta dropdown shift sebelum/sesudah) otomatis mengikuti `displayedDate` yang sedang dipilih.

### E. Aturan Pencocokan Kode Shift & Daftar Rekan Satu Shift
Kode jadwal dinormalisasi ke huruf kapital (`trim().toUpperCase()`). Perilaku tampilan berdasarkan kode milik pengguna aktif pada `displayedDate.day` (hari ke-D):

- Kode Pengguna **`P1`** atau **`R`**:
  - Status yang Ditampilkan: Shift `P1` / Reguler (`R`)
  - Daftar Rekan Satu Shift: Semua rekan lain yang berkode **`P1` ATAU `R`** pada hari ke-D (berlaku dua arah)
- Kode Pengguna **`P2`**:
  - Status yang Ditampilkan: Shift `P2`
  - Daftar Rekan Satu Shift: Semua rekan lain yang berkode **`P2`** pada hari ke-D
- Kode Pengguna **`P3`**:
  - Status yang Ditampilkan: Shift `P3`
  - Daftar Rekan Satu Shift: Semua rekan lain yang berkode **`P3`** pada hari ke-D
- Kode Pengguna **`L`**:
  - Status yang Ditampilkan: **"Anda Libur"**
  - Daftar Rekan Satu Shift: **Kosong** (tidak menampilkan daftar rekan)
- Kode Pengguna **`C`**:
  - Status yang Ditampilkan: **"Anda Cuti"**
  - Daftar Rekan Satu Shift: **Kosong** (tidak menampilkan daftar rekan)
- Kode Pengguna **Kode Lain (misal `S`, `I`, `DL`)**:
  - Status yang Ditampilkan: Status `[KODE]`
  - Daftar Rekan Satu Shift: Semua rekan lain yang berkode sama persis (`[KODE]`) pada hari ke-D
- Kode Pengguna **Kosong (`""`)**:
  - Status yang Ditampilkan: **"Belum Ada Jadwal"**
  - Daftar Rekan Satu Shift: **Kosong** (tidak menampilkan daftar rekan)

**Catatan Tambahan:**
- **Pengecualian Diri Sendiri:** Nama pengguna aktif **tidak boleh** muncul di dalam daftar rekan satu shift.
- **Sisa Hari Akhir Bulan:** Jika bulan target memiliki 28, 29, atau 30 hari sementara data yang tersimpan memiliki 31 kolom, kolom tanggal di atas jumlah hari bulan tersebut diabaikan.

### F. Aturan Pekerja Shift Sebelum & Sesudah Pengguna Aktif
Siklus rotasi shift harian berurutan dari **`P1` (atau `R`) -> `P2` -> `P3` -> `P1` (atau `R`) hari berikutnya**. Fitur ini hanya aktif apabila kode pengguna pada `displayedDate` (hari ke-D) adalah shift kerja (`P1`, `R`, `P2`, atau `P3`):

- Kode Pengguna (Hari ke-D) **`P1`** atau **`R`**:
  - Pekerja Shift Sebelumnya (Dropdown Atas): Personil berkode **`P3`** pada **Hari ke-(D - 1)** *(kemarin)*
  - Pekerja Shift Setelahnya (Dropdown Bawah): Personil berkode **`P2`** pada **Hari ke-D** *(hari yang dipilih)*
- Kode Pengguna (Hari ke-D) **`P2`**:
  - Pekerja Shift Sebelumnya (Dropdown Atas): Personil berkode **`P1` atau `R`** pada **Hari ke-D** *(hari yang dipilih)*
  - Pekerja Shift Setelahnya (Dropdown Bawah): Personil berkode **`P3`** pada **Hari ke-D** *(hari yang dipilih)*
- Kode Pengguna (Hari ke-D) **`P3`**:
  - Pekerja Shift Sebelumnya (Dropdown Atas): Personil berkode **`P2`** pada **Hari ke-D** *(hari yang dipilih)*
  - Pekerja Shift Setelahnya (Dropdown Bawah): Personil berkode **`P1` atau `R`** pada **Hari ke-(D + 1)** *(besok)*

**Aturan Batas Bulan (Edge Cases Lintas Tanggal):**
- **Jika pengguna `P1`/`R` pada Tanggal 1 (D = 1):** Data hari ke-(D - 1) berada di bulan sebelumnya yang tidak disimpan di aplikasi -> tampilkan pesan informatif di dalam dropdown: *"Data jadwal bulan sebelumnya tidak tersedia"*.
- **Jika pengguna `P3` pada Hari Terakhir Bulan (D = daysInMonth):** Data hari ke-(D + 1) adalah tanggal 1 bulan berikutnya. Jika `upcoming_schedule` tersedia, ambil data tanggal 1 dari `upcoming_schedule`; jika belum tersedia (`null`), tampilkan pesan informatif di dalam dropdown: *"Jadwal bulan berikutnya belum tersedia"*.

---

## 3. Data & Parser Specification (Format Input, Validasi & Skema JSON)

### A. Format Input Copy-Paste Excel Online
Teks berasal dari salinan tabel Excel online (baris dipisahkan `\n` atau `\r\n`, kolom dipisahkan `\t`). Jumlah baris (personil) dan kolom (hari) bersifat dinamis.

Contoh Input:
Alfat Mahardika	L	L	P3	L	L	P1	P3	L	L	P1	P3	L	L	P1	P2	P3	P3	L	L	P1	P1	P1	P2	P3	L	L	C	C	C	C	L
Rio Bagus Setiawan	L	L	P2	L	P2	L	P2	L	L	P1	P1	P1	P3	L	L	P1	P1	P3	L	L	P1	P1	P2	L	P1	P3	L	L	P2	P2	P2
Sulis Tiyah	P1	P2	L	L	L	P2	P2	P2	P2	L	L	P2	P2	P2	P2	P2	L	L	L	L	L	P2	P2	P2	P2	L	L	L	P1	P1	P1				

### B. Aturan Pembersihan & Validasi Parser Lanjutan
1. **Sanitasi Baris & Deteksi Header:**
   - Pecah teks berdasarkan newline (`\r?\n`).
   - Abaikan baris yang benar-benar kosong (`line.trim().isEmpty`).
   - Pada setiap baris, hapus karakter `\t` dan spasi berlebih hanya di ujung kanan baris (`replaceAll(RegExp(r'[\t\s]+$'), '')`), agar sel kosong tambahan di kanan (seperti pada baris Sulis Tiyah) tidak terbaca sebagai kolom tanggal tambahan.
   - Abaikan Baris Header Tanggal (jika ikut tersalin): Jika kolom indeks 0 kosong atau bernilai `"NAMA"` / `"NAME"` (case-insensitive) DAN kolom indeks 1 bernilai `"1"`, lewati baris tersebut.

2. **Ekstraksi & Normalisasi Jumlah Kolom Dinamis:**
   - Pecah setiap baris valid dengan delimiter `\t`.
   - Indeks 0: `name` (di-trim). Jika `name.isEmpty`, tolak baris atau anggap format tidak valid.
   - Indeks 1..N: `shifts` (list kode tanggal 1 sampai N, masing-masing di-trim dan di-uppercase).

3. **Validasi Format Minimal:**
   - Jika setelah pembersihan tidak ditemukan satu pun baris personil yang valid, atau baris memiliki kurang dari 2 kolom (tidak ada kode shift sama sekali, misalnya user tidak sengaja menyalin link/chat biasa tanpa tab), tolak seluruh input dengan pesan error `"Format jadwal tidak valid"` tanpa menghapus jadwal lama.

4. **Normalisasi Kolom Antar-Baris:**
   - Hitung jumlah kolom shift terbanyak (`maxShiftCols`) di antara seluruh baris personil yang diparsing. Jika ada baris personil yang kolom akhirnya terpotong karena sel ujung kanannya kosong di Excel, tambahkan string kosong `""` di akhir list shifts baris tersebut hingga panjangnya sama dengan `maxShiftCols`.

5. **Konfirmasi Ketidaksesuaian Jumlah Hari Bulan:**
   - Hitung `expectedDays = DateUtils.getDaysInMonth(targetYear, targetMonth)` (bernilai `28`, `29`, `30`, atau `31`).
   - Bandingkan `maxShiftCols` dengan `expectedDays`:
   - Jika `maxShiftCols != expectedDays` (contoh: bulan target memiliki 31 hari, namun data yang ditempel hanya berisi 30 kolom tanggal):
     - Tampilkan Dialog Konfirmasi kepada pengguna:
       *"Bulan [Nama Bulan Tahun] memiliki [31] hari, namun data yang Anda tempel berisi [30] hari. Apakah Anda tetap ingin menyimpan data ini?"*
     - Pilihan tombol: **Batal** (batalkan penyimpanan, pertahankan data lama) dan **Tetap Simpan** (lanjut simpan data).

### C. Struktur Skema JSON Lokal
Seluruh state aplikasi disimpan dalam penyimpanan lokal (misalnya key `"app_state"` di SharedPreferences berupa string JSON ter-encode):

{
  "selected_user_name": "Rio Bagus Setiawan",
  "active_schedule": {
    "year": 2026,
    "month": 12,
    "records": [
      {
        "name": "Alfat Mahardika",
        "shifts": ["L", "L", "P3", "L", "L", "P1", "P3", "L", "L", "P1", "P3", "L", "L", "P1", "P2", "P3", "P3", "L", "L", "P1", "P1", "P1", "P2", "P3", "L", "L", "C", "C", "C", "C", "L"]
      },
      {
        "name": "Rio Bagus Setiawan",
        "shifts": ["L", "L", "P2", "L", "P2", "L", "P2", "L", "L", "P1", "P1", "P1", "P3", "L", "L", "P1", "P1", "P3", "L", "L", "P1", "P1", "P2", "L", "P1", "P3", "L", "L", "P2", "P2", "P2"]
      }
    ]
  },
  "upcoming_schedule": {
    "year": 2027,
    "month": 1,
    "records": []
  }
}

**Catatan Skema:** `selected_user_name`, `active_schedule`, dan `upcoming_schedule` bertipe nullable (`null` saat aplikasi pertama kali dibuka sebelum ada data). Panjang array `records` dan `shifts` bersifat dinamis.

---

## 4. UI/UX Wireframe & State Specification

### A. Layout Layar Utama (3 Zona Vertikal)

1. **Zona 1 — Header Identitas & Aksi (Top Section):**
   - Menampilkan label kecil `"Pengguna Aktif"` dan nama pengguna saat ini (misal: `Rio Bagus Setiawan`) dengan `maxLines: 2` dan `overflow: TextOverflow.ellipsis`.
   - Dua tombol aksi yang mudah dijangkau:
     - **Ganti Pengguna:** Membuka modal bottom sheet / dialog daftar seluruh personil dari `active_schedule` (dilengkapi kolom filter/pencarian teks untuk mempercepat pemilihan nama).
     - **Update Jadwal:** Membuka halaman/dialog input untuk menempel jadwal baru.
   - **Banner Antrean (Kondisional):** Jika `upcoming_schedule != null`, tampilkan banner ringkas di bawah header:
     *"Jadwal bulan berikutnya ([Bulan Tahun]) tersimpan — aktif otomatis tgl 1 pukul 07:00"*.

2. **Zona 2 — Kartu Tanggal, Navigasi Hari, Kalender & Status Shift (Middle Section):**
   - Baris navigasi tanggal yang memuat:
     - **Tombol Panah Kiri (`<`):** Menggeser tanggal ke hari sebelumnya (-1), nonaktif saat tanggal 1.
     - **Area Tanggal Interaktif (`displayedDate`):** Menampilkan teks tanggal (contoh `Sabtu, 5 Desember 2026`) disertai ikon kalender kecil. Ketika diketuk, membuka modal bottom sheet **Kalender Bulan Aktif** yang menampilkan grid seluruh tanggal bulan ini beserta kode shift pengguna di tiap kotak tanggal.
     - **Tombol Panah Kanan (`>`):** Menggeser tanggal ke hari berikutnya (+1), nonaktif saat tanggal terakhir bulan aktif.
   - **Keterangan Kontekstual:**
     - Jika sedang berada pada tanggal bawaan (`offset == 0`) dan `now.hour < 7`, tampilkan keterangan kecil: *"Menampilkan jadwal kemarin (pergantian shift pukul 07:00)"*.
     - Jika sedang menelusuri tanggal lain (`offset != 0`), tampilkan tombol/tautan ringkas **"Kembali ke Hari Ini"** untuk kembali ke tanggal efektif saat ini.
   - Menampilkan indikator/badge besar kode shift pengguna pada tanggal tersebut (`Shift P1`, `Reguler (R)`, `Shift P2`, `Shift P3`, `Libur`, atau `Cuti`).

3. **Zona 3 — Area Rekan Satu Shift & Dropdown Shift Sebelum/Sesudah (Bottom Section):**
   - **Kondisi Masuk Kerja (`P1`, `R`, `P2`, `P3`):** Seluruh konten di Zona 3 dibungkus dalam satu area scrollable (`ListView` / `SingleChildScrollView`) dengan urutan vertikal wajib sebagai berikut:
     1. **Dropdown / Accordion Atas (Tertutup secara default):**
        - Tombol/kartu lipat (`ExpansionTile`, `initiallyExpanded: false`) berlabel *"Lihat Shift Sebelumnya ([Kode Shift Sebelumnya])"*. Saat diketuk/dibuka, menampilkan daftar nama personil yang bertugas pada shift sebelum pengguna (sesuai aturan Bagian 2.F).
     2. **Header & Daftar Rekan Satu Shift:**
        - Teks judul *"Rekan Satu Shift ([Jumlah] orang)"*, diikuti daftar nama rekan satu shift (tanpa nama pengguna aktif). Jika pengguna masuk sendirian tanpa rekan lain, tampilkan pesan *"Tidak ada rekan lain pada shift ini"*.
     3. **Dropdown / Accordion Bawah (Tertutup secara default):**
        - Tombol/kartu lipat (`ExpansionTile`, `initiallyExpanded: false`) berlabel *"Lihat Shift Setelahnya ([Kode Shift Setelahnya])"* yang berada tepat di bawah daftar rekan satu shift. Saat diketuk/dibuka, menampilkan daftar nama personil yang bertugas pada shift setelah pengguna (sesuai aturan Bagian 2.F).
   - **Kondisi Libur / Cuti (`L` atau `C`):**
     - Tampilkan kartu terpusat bertuliskan **"Anda Libur"** (jika `L`) atau **"Anda Cuti"** (jika `C`) tanpa daftar rekan kerja maupun dropdown shift sebelum/sesudah.

### B. Alur Dialog / Halaman Paste Jadwal
- Menyediakan tombol utama **Tempel dari Clipboard** (membaca `Clipboard.getData(Clipboard.kTextPlain)`) serta opsi kotak teks (`TextField` multiline) sebagai cadangan jika pengguna ingin menempel manual.
- Setelah tombol proses ditekan:
  1. Jalankan parser & validasi (Bagian 3.B).
  2. Jika jumlah hari berbeda dari kalender bulan target, tampilkan dialog konfirmasi.
  3. Simpan ke `active_schedule` (jika `now.day <= thresholdDay`) atau `upcoming_schedule` (jika `now.day > thresholdDay`), lalu tampilkan `SnackBar` konfirmasi penyimpanan.

### C. State Khusus (Empty State & Edge Cases)
- **First Run (Database Kosong / `active_schedule == null`):**
  - Langsung tampilkan layar Input Jadwal (Empty State) dengan penjelasan singkat dan tombol utama **Tempel Jadwal dari Clipboard**.
  - Setelah jadwal pertama kali tersimpan, otomatis munculkan pemilih identitas pengguna (*"Siapa nama Anda di jadwal ini?"*).
- **Nama Pengguna Tidak Ditemukan Setelah Update:**
  - Jika jadwal baru berhasil disimpan namun `selected_user_name` tidak ditemukan di daftar `records` baru, otomatis tampilkan dialog untuk memilih ulang identitas pengguna.
- **Bulan Sudah Berganti Namun Jadwal Baru Belum Diinput:**
  - Jika `active_schedule` memiliki year/month yang lebih lama dari `baseEffectiveDate` (dan `upcoming_schedule == null`), tampilkan kartu pemberitahuan di layar utama: *"Jadwal untuk bulan [Bulan Tahun Efektif] belum diinput"* beserta tombol **Update Jadwal**.

---

## 5. QA Acceptance Criteria (Skenario Pengujian Wajib)

- **QA-01 — Input Pertama Kali & Sanitasi Dinamis**
  - **Langkah Pengujian:** Paste sampel dengan jumlah personil acak (misal 15 atau 38 baris, termasuk trailing tabs) saat database kosong.
  - **Hasil yang Diharapkan:** Aplikasi membaca seluruh personil dan kolom tanggal secara dinamis tanpa error, lalu meminta user memilih namanya sendiri.

- **QA-02 — Aturan Cutoff Jam 07:00**
  - **Langkah Pengujian:** Set jam perangkat ke tanggal 5 pukul 06:59, lalu ubah ke 07:00.
  - **Hasil yang Diharapkan:** Pada 06:59 aplikasi menampilkan jadwal tanggal 4. Pada 07:00 aplikasi berubah menampilkan jadwal tanggal 5.

- **QA-03 — Penggabungan P1 dan R**
  - **Langkah Pengujian:** Pilih user berkode P1 pada tanggal tertentu (misal Rio Bagus Setiawan tgl 10), lalu uji juga user berkode R (Adinda Ayu Fatimah tgl 10).
  - **Hasil yang Diharapkan:** Keduanya saling menampilkan daftar rekan yang berkode P1 maupun R, dan nama user aktif tidak muncul di daftar.

- **QA-04 — Status L dan C**
  - **Langkah Pengujian:** Pilih user yang pada tanggal efektif memiliki kode L, lalu uji tanggal dengan kode C.
  - **Hasil yang Diharapkan:** Layar menampilkan "Anda Libur" / "Anda Cuti"; daftar rekan dan dropdown shift sebelum/sesudah disembunyikan.

- **QA-05 — Input H-3 vs Tanggal 1–27 (Dinamis)**
  - **Langkah Pengujian:** Set tanggal perangkat ke 29 Desember (31 hari -> H-3) lalu paste jadwal baru. Ulangi tes pada 26 Februari (28 hari -> H-3).
  - **Hasil yang Diharapkan:** Data masuk ke `upcoming_schedule`, banner antrean muncul, dan jadwal bulan berjalan tetap tampil hingga tgl 1 pukul 07:00.

- **QA-06 — Transisi Dini Hari Tanggal 1**
  - **Langkah Pengujian:** Dengan `upcoming_schedule` terisi untuk Januari, set jam perangkat ke 1 Januari pukul 02:00, lalu ubah ke 07:00.
  - **Hasil yang Diharapkan:** Pada 02:00 masih membaca 31 Desember dari jadwal lama. Pada 07:00 otomatis mempromosikan jadwal Januari dan membaca 1 Januari.

- **QA-07 — Konfirmasi Jumlah Hari Tidak Cocok**
  - **Langkah Pengujian:** Pada bulan 31 hari, paste data jadwal yang hanya memiliki 30 kolom tanggal.
  - **Hasil yang Diharapkan:** Muncul dialog konfirmasi ketidaksesuaian jumlah hari (31 vs 30) dengan opsi Batal dan Tetap Simpan.

- **QA-08 — Paste Teks Acak (Invalid Input)**
  - **Langkah Pengujian:** Salin teks biasa (bukan tabel jadwal) lalu tekan Tempel dari Clipboard.
  - **Hasil yang Diharapkan:** Aplikasi menampilkan pesan format tidak valid dan tidak menghapus jadwal aktif yang sudah tersimpan.

- **QA-09 — Dropdown Shift Sebelum & Sesudah (Intra-Hari)**
  - **Langkah Pengujian:** Pilih user dengan jadwal P2 pada tanggal 10. Periksa kondisi awal UI, lalu ketuk dropdown atas dan dropdown bawah.
  - **Hasil yang Diharapkan:** Awalnya kedua dropdown tertutup. Dropdown atas (di atas teks "Rekan Satu Shift") menampilkan daftar P1 & R tgl 10; dropdown bawah (di bawah daftar rekan) menampilkan daftar P3 tgl 10.

- **QA-10 — Dropdown Shift Lintas Hari & Batas Bulan**
  - **Langkah Pengujian:** Uji user berkode P1 pada tanggal 10 dan tanggal 1; uji juga user berkode P3 pada tanggal 10 dan tanggal terakhir bulan.
  - **Hasil yang Diharapkan:** Pada tgl 10, P1 menampilkan P3 tgl 9 (atas) dan P2 tgl 10 (bawah); pada tgl 1, dropdown atas menampilkan pesan data bulan lalu tidak tersedia. Pada tgl 10, P3 menampilkan P2 tgl 10 (atas) dan P1 & R tgl 11 (bawah).

- **QA-11 — Navigasi Panah Kiri / Kanan & Batas Bulan**
  - **Langkah Pengujian:** Pada tanggal 5, tekan tombol panah kiri berulang kali sampai tanggal 1, lalu tekan panah kanan berulang kali sampai akhir bulan (misal tgl 31), lalu tekan tombol kembali ke hari ini.
  - **Hasil yang Diharapkan:** Tanggal, kode shift, daftar rekan, dan dropdown shift berubah mengikuti tanggal yang dipilih. Panah kiri nonaktif di tgl 1, panah kanan nonaktif di tanggal terakhir bulan, dan tombol Kembali ke Hari Ini mengembalikan layar ke tgl 5.

- **QA-12 — Navigasi Kalender Bulan Aktif (Zona 2)**
  - **Langkah Pengujian:** Ketuk teks tanggal/ikon kalender di Zona 2, amati tampilan tiap kotak tanggal, lalu pilih salah satu tanggal (misal tgl 25).
  - **Hasil yang Diharapkan:** Muncul kalender bulan aktif saja di mana setiap kotak menampilkan angka tanggal dan kode shift pengguna. Saat tgl 25 diketuk, kalender tertutup dan layar utama langsung menampilkan jadwal tgl 25 beserta tombol Kembali ke Hari Ini.