<div align="center">

<img src="screenshots/banner.png" alt="ThermoScope — Android thermal & power diagnostics over ADB" width="100%">

<br>

![Version](https://img.shields.io/badge/version-2.1-ff5a3c?style=for-the-badge)
![Bash](https://img.shields.io/badge/bash-4%2B-4EAA25?style=for-the-badge&logo=gnubash&logoColor=white)
![Platform](https://img.shields.io/badge/Termux%20%7C%20Linux%20%7C%20macOS-supported-3b82f6?style=for-the-badge)
![Mode](https://img.shields.io/badge/default-read--only-22c55e?style=for-the-badge)

**Temukan aplikasi yang membuat perangkat Android Anda panas dan boros baterai.**
<br>
Analisis lewat ADB, tanpa root, tanpa instalasi aplikasi tambahan di perangkat.

[Quick Start](#quick-start) · [Aktifkan ADB](#panduan-mengaktifkan-adb) · [Penggunaan](#penggunaan) · [Cara Baca Hasil](#cara-membaca-hasil) · [FAQ](#faq--troubleshooting)

</div>

---

## Tentang ThermoScope

ThermoScope adalah *command-line tool* ringan yang mengumpulkan data diagnostik dari perangkat Android melalui **Android Debug Bridge (ADB)**, lalu merangkumnya menjadi daftar **kandidat penyebab panas** lengkap dengan skor dan alasannya.

Alih-alih membuka satu per satu menu baterai, CPU, dan log, Anda cukup menjalankan satu perintah.

| Fitur | Keterangan |
|---|---|
| **Snapshot perangkat** | Suhu, level baterai, health, status pengisian, dan kondisi layar |
| **Analisis CPU** | Proses dengan beban tertinggi, dipetakan ke nama aplikasi |
| **Konsumsi daya per aplikasi** | Berdasarkan `dumpsys batterystats` sejak pengisian terakhir |
| **Wakelock & alarm** | Mendeteksi aplikasi yang menahan perangkat tetap aktif atau terlalu sering membangunkannya |
| **Skor kandidat** | Sinyal digabung menjadi satu skor agar mudah diprioritaskan |
| **Mode pantau** | Sampling berkala untuk menemukan aplikasi yang *konsisten* bermasalah |
| **Pembersihan terpandu** | Force-stop per aplikasi, selalu dengan konfirmasi |
| **Dwibahasa** | Indonesia & Inggris, mengikuti bahasa perangkat target |

> [!IMPORTANT]
> **Aman secara default.** Tanpa opsi tambahan, ThermoScope hanya *membaca* data. Tidak ada uninstall, disable aplikasi, penghapusan data, maupun perubahan pengaturan.

---

## Quick Start

```bash
# 1. Pasang dependensi (pilih sesuai sistem Anda)
pkg install bash android-tools         # Termux
sudo apt install bash adb              # Debian / Ubuntu
brew install bash android-platform-tools   # macOS

# 2. Beri izin eksekusi
chmod +x thermoscope.sh

# 3. Jalankan
./thermoscope.sh
```

Pastikan ADB sudah aktif di perangkat. Belum? Ikuti [panduan di bawah](#panduan-mengaktifkan-adb).

<div align="center">
<img src="screenshots/02-laporan-bagian-1.png" alt="Contoh laporan ThermoScope" width="85%">
<br><sub>Contoh laporan (menggunakan data simulasi)</sub>
</div>

---

## Prasyarat

| Komponen | Wajib | Catatan |
|---|:---:|---|
| `bash` 4.0+ | Ya | macOS membawa bash 3.2 secara bawaan, perbarui lewat `brew install bash` |
| `adb` | Ya | Bagian dari Android platform-tools |
| Perangkat Android | Ya | USB debugging **atau** Wireless debugging aktif |
| `aapt` / `aapt2` + `python3` | Opsional | Opsional, untuk menampilkan nama aplikasi otomatis. Tanpa ini, yang tampil adalah nama package |

> [!NOTE]
> Menjalankan `sh thermoscope.sh` tidak masalah. Script otomatis beralih ke `bash`.
>
> **Pengguna Windows:** gunakan WSL atau Git Bash. Untuk WSL, koneksi *wireless* jauh lebih mudah daripada USB.

---

## Panduan Mengaktifkan ADB

Bagian ini menjelaskan cara menyiapkan perangkat Android Anda dari nol. Ada dua jalur: **USB** (paling stabil) dan **Wireless** (tanpa kabel, Android 11+).

### Langkah 1 — Aktifkan Opsi Pengembang

Buka **Pengaturan → Tentang ponsel**, lalu **ketuk "Nomor versi" sebanyak 7 kali** sampai muncul pesan bahwa mode pengembang aktif. Masukkan PIN/pola layar jika diminta.

Nama dan lokasi menu sedikit berbeda antar merek:

<details>
<summary><b>Lihat lokasi "Nomor versi" per merek</b></summary>

<br>

| Merek / Antarmuka | Lokasi menu |
|---|---|
| **Android murni / Pixel** | Pengaturan → Tentang ponsel → **Nomor versi** |
| **Xiaomi / Redmi / POCO** (MIUI, HyperOS) | Pengaturan → Tentang ponsel → **Versi MIUI** atau **Versi OS** |
| **Samsung** (One UI) | Pengaturan → Tentang ponsel → Informasi perangkat lunak → **Nomor versi** |
| **OPPO / Realme / OnePlus** (ColorOS, realme UI) | Pengaturan → Tentang perangkat → Versi → **Nomor versi** |
| **vivo / iQOO** (Funtouch, OriginOS) | Pengaturan → Tentang ponsel → Informasi versi → **Versi perangkat lunak** |
| **Infinix / Tecno / itel** (XOS, HiOS) | Pengaturan → Tentang ponsel → **Nomor versi** |

Nama menu dapat berbeda tergantung versi OS. Jika tidak ketemu, cari kata kunci **"Nomor versi"** atau **"Build number"** di kolom pencarian Pengaturan.

</details>

### Langkah 2 — Buka Opsi Pengembang

Menu **Opsi pengembang** (*Developer options*) sekarang tersedia di:

- **Pengaturan → Sistem → Opsi pengembang** (Android murni, Samsung, sebagian besar merek)
- **Pengaturan → Pengaturan tambahan → Opsi pengembang** (Xiaomi / Redmi / POCO, OPPO / Realme)

### Langkah 3A — Jalur USB

1. Di **Opsi pengembang**, aktifkan **Debugging USB** (*USB debugging*).
2. Hubungkan perangkat ke komputer dengan kabel data (bukan kabel khusus pengisian daya).
3. Jika muncul dialog **"Izinkan debugging USB?"**, centang **"Selalu izinkan dari komputer ini"**, lalu ketuk **Izinkan**.
4. Verifikasi di komputer:

   ```bash
   adb devices
   ```

   Hasil yang diharapkan:

   ```text
   List of devices attached
   R58M123ABCD     device
   ```

   Status `device` berarti siap dipakai. Lanjut ke [Penggunaan](#penggunaan).

### Langkah 3B — Jalur Wireless (Android 11+)

Tanpa kabel. Perangkat dan komputer harus berada di **jaringan Wi-Fi yang sama**.

1. Di **Opsi pengembang**, aktifkan **Debugging nirkabel** (*Wireless debugging*), lalu izinkan jaringan Wi-Fi saat diminta.
2. Ketuk teks **Debugging nirkabel** (bukan hanya saklarnya) untuk membuka halaman detail.
3. **Pairing (cukup sekali):**
   - Ketuk **Sambungkan perangkat dengan kode penyambungan** (*Pair device with pairing code*).
   - Akan tampil **IP:PORT pairing** dan **kode 6 digit**.
   - Di komputer, jalankan:

     ```bash
     adb pair 192.168.1.10:37215
     ```

     Lalu masukkan kode 6 digit tersebut saat diminta.
4. **Connect:** kembali ke halaman utama Debugging nirkabel. Perhatikan **Alamat IP & Port** di sana (port-nya *berbeda* dari port pairing), lalu:

   ```bash
   adb connect 192.168.1.10:41873
   ```

5. Verifikasi dengan `adb devices`. Entri `192.168.1.10:41873    device` menandakan koneksi berhasil.

> [!TIP]
> Anda bisa melewati langkah `adb connect` manual. Jalankan saja `./thermoscope.sh --target 192.168.1.10:41873` dan ThermoScope akan mencoba menyambungkan sendiri.

<details>
<summary><b>Menjalankan ThermoScope langsung dari Termux di perangkat yang sama</b></summary>

<br>

Anda bisa menganalisis perangkat yang sedang Anda pegang menggunakan Termux:

1. Pasang Termux, lalu jalankan `pkg install bash android-tools`.
2. Pastikan perangkat terhubung ke Wi-Fi, lalu aktifkan **Debugging nirkabel**.
3. Buka dialog **kode penyambungan** dan tampilkan Termux berdampingan dengan **mode layar terbagi** atau **jendela mengambang**. Dialog pairing akan tertutup bila Anda berpindah aplikasi sepenuhnya.
4. Di Termux, jalankan `adb pair IP:PORT_PAIRING` lalu masukkan kode 6 digit.
5. Jalankan `adb connect IP:PORT` dengan port dari halaman utama Debugging nirkabel, lalu `./thermoscope.sh --target IP:PORT`.

</details>

<details>
<summary><b>Android 10 ke bawah (tanpa menu Wireless debugging)</b></summary>

<br>

Wireless debugging bawaan baru tersedia sejak Android 11. Di versi lebih lama, siapkan lewat USB satu kali:

```bash
adb devices            # pastikan terdeteksi lewat USB
adb tcpip 5555         # alihkan adbd ke mode TCP/IP
# cabut kabel USB
adb connect 192.168.1.10:5555
```

IP perangkat bisa dilihat di **Pengaturan → Tentang ponsel → Status**. Pengaturan ini hilang setelah perangkat di-*restart*.

</details>

### Langkah 4 — Pasang ADB di komputer

| Sistem | Perintah |
|---|---|
| Termux | `pkg install android-tools` |
| Debian / Ubuntu | `sudo apt install adb` |
| macOS | `brew install android-platform-tools` |
| Windows | Unduh *SDK Platform-Tools* dari situs resmi Android Developers, ekstrak, lalu tambahkan foldernya ke `PATH` |

### Praktik keamanan setelah selesai

> [!WARNING]
> Debugging memberi akses luas ke perangkat. Biasakan:
> - Hanya menyetujui dialog **"Izinkan debugging USB?"** dari komputer yang Anda kenal.
> - Mematikan **Debugging USB** dan **Debugging nirkabel** setelah selesai.
> - Mencabut otorisasi lama lewat **Opsi pengembang → Cabut otorisasi debugging USB**.
> - Menghindari Wireless debugging di jaringan Wi-Fi publik.

---

## Penggunaan

```text
 ┌──────────────┐     ADB      ┌──────────────┐     ┌───────────────┐
 │ thermoscope  │ ───────────▶ │   Perangkat  │ ──▶ │ Data: suhu,   │
 │     .sh      │              │   Android    │     │ CPU, daya,    │
 └──────────────┘              └──────────────┘     │ wakelock, ... │
                                                    └───────┬───────┘
                                                            ▼
                                            Skor & daftar kandidat penyebab panas
```

### Mode 1 — Laporan (read-only)

```bash
./thermoscope.sh
```

Tanpa `--target`, ThermoScope menampilkan daftar perangkat ADB lalu menanyakan `IP:port`. Tekan **Enter** untuk memakai perangkat yang sudah terhubung (ditampilkan dalam tanda `[ ]`).

<div align="center">
<img src="screenshots/02-laporan-bagian-1.png" alt="Laporan: perangkat, CPU, dan daya" width="85%">
<br><br>
<img src="screenshots/03-laporan-bagian-2.png" alt="Laporan: wakelock, alarm, dan kandidat penyebab panas" width="85%">
</div>

### Mode 2 — Pantau (`--watch`)

```bash
./thermoscope.sh --watch 10
```

Mengambil sampel setiap 30 detik selama N menit (bawaan: 5 menit), lalu menampilkan aplikasi yang **konsisten tinggi** beserta suhu tertinggi selama pemantauan. Cocok untuk masalah yang muncul hilang.

<div align="center">
<img src="screenshots/04-mode-pantau.png" alt="Hasil mode pantau" width="60%">
</div>

### Mode 3 — Pembersihan (`--clean`)

```bash
./thermoscope.sh --clean
```

Untuk setiap kandidat, ThermoScope meminta konfirmasi sebelum bertindak:

| Input | Aksi |
|:---:|---|
| `y` | Force-stop aplikasi tersebut |
| `n` atau Enter | Lewati |
| `q` | Berhenti, sisa daftar tidak diproses |

<div align="center">
<img src="screenshots/05-mode-clean.png" alt="Mode pembersihan interaktif" width="75%">
</div>

> [!NOTE]
> Force-stop bersifat **sementara**. Aplikasi dapat berjalan kembali dengan sendirinya. Jika aplikasi yang sama terus muncul, batasi penggunaan baterainya lewat Pengaturan atau pertimbangkan untuk mencopot pemasangannya secara manual.

### Referensi opsi

| Opsi | Fungsi |
|---|---|
| *(tanpa opsi)* | Laporan read-only |
| `--clean` | Pembersihan interaktif (force-stop per aplikasi, dengan konfirmasi) |
| `--watch [menit]` | Pantau berkala untuk menemukan aplikasi yang konsisten tinggi (bawaan 5 menit) |
| `--target IP:PORT` | Langsung memakai alamat ADB tertentu tanpa prompt. Serial USB dari `adb devices` juga didukung |
| `--lang id\|en` | Paksa bahasa. Bawaan: mengikuti bahasa perangkat target |
| `-h`, `--help` | Tampilkan bantuan |
| `--version` | Tampilkan versi |

```bash
./thermoscope.sh --lang en --target 192.168.1.10:5555
./thermoscope.sh --watch 10
./thermoscope.sh --clean
```

<details>
<summary><b>Tampilan <code>--help</code></b></summary>

<br>

<img src="screenshots/01-bantuan.png" alt="Output --help" width="75%">

</details>

---

## Cara Membaca Hasil

| Bagian laporan | Isi |
|---|---|
| **Perangkat & baterai** | Model, versi Android, uptime, level, suhu, health, status pengisian, kondisi layar. Peringatan muncul jika suhu ≥ 42 °C |
| **CPU teratas** | Snapshot proses dengan beban CPU tertinggi |
| **Konsumsi daya per app** | Estimasi mAh sejak pengisian terakhir |
| **Wakelock aktif** | Aplikasi yang sedang menahan perangkat agar tidak tidur |
| **Alarm / wakeup teratas** | Aplikasi yang sering membangunkan perangkat |
| **Whitelist Doze** | Aplikasi yang dikecualikan dari penghemat daya Doze |
| **Crash / ANR terakhir** | Jumlah crash dan *Application Not Responding* di log |
| **Tersangka panas (skor)** | Ringkasan akhir, diurutkan dari skor tertinggi beserta alasannya |

Saat perangkat sedang diisi daya, ThermoScope menambahkan catatan bahwa panas dalam kondisi ini wajar, namun data CPU tetap dihitung.

### Sistem skor

Setiap aplikasi **pengguna** menerima poin dari beberapa sinyal. Semakin tinggi skor, semakin layak diselidiki.

| Sinyal | Poin |
|---|:---:|
| CPU ≥ 50% / ≥ 20% / ≥ 5% / ≥ 1% | 12 / 8 / 4 / 1 |
| Aktif (CPU ≥ 1%) saat layar mati | +3 |
| Memegang wakelock | +6 |
| Wakeup alarm per hari ≥ 100 / 50 / 20 / 5 / 1 | 6 / 5 / 4 / 3 / 2 |
| Terdaftar di whitelist Doze | +1 |
| Pemakaian daya ≥ 20 / 10 / 5 / 2 / 1 mAh | 10 / 7 / 4 / 2 / 1 |

**Tidak dinilai:** komponen inti Android, aplikasi bawaan vendor (Xiaomi, Samsung, OPPO, vivo, dsb.), Google Play Services, keyboard (IME), dan Termux.

Pada mode `--watch`, sebuah aplikasi dihitung "terdeteksi" pada satu sampel bila CPU-nya ≥ 5% (layar menyala) atau ≥ 1% (layar mati).

---

## Keamanan & Batasan

- Mode bawaan hanya menjalankan perintah **baca** melalui `adb shell`.
- `--clean` hanya menjalankan `am force-stop`, dan hanya setelah Anda mengetik `y` untuk aplikasi tersebut.
- Hanya aplikasi dengan skor **≥ 2** yang ditawarkan untuk dihentikan.
- Komponen inti sistem, **WhatsApp**, dan **Termux** selalu dilewati.
- Tidak ada uninstall, disable, *clear data*, maupun perubahan pengaturan.

---

## Konfigurasi

| Environment variable | Fungsi | Bawaan |
|---|---|---|
| `THERMOSCOPE_LOG` | Lokasi file log | `~/thermoscope.log` |
| `THERMOSCOPE_LANG` | Paksa bahasa (`id` / `en`) | Otomatis |
| `THERMOSCOPE_LABEL_CACHE` | Lokasi cache nama aplikasi | `~/.thermoscope_labels` |
| `THERMOSCOPE_LABEL_BUDGET` | Batas aplikasi yang dicari namanya otomatis per eksekusi | `12` |

Seluruh output ikut dicatat ke file log, sehingga mudah dibaca ulang atau dibagikan saat melaporkan masalah.

```bash
THERMOSCOPE_LOG=./hasil.log ./thermoscope.sh --lang id
```

---

## FAQ & Troubleshooting

<details>
<summary><b><code>thermoscope.sh requires bash 4+</code></b></summary>

<br>

Versi bash Anda terlalu lama (umum di macOS). Perbarui lalu jalankan ulang:

```bash
brew install bash        # macOS
pkg install bash         # Termux
sudo apt install bash    # Debian / Ubuntu
bash thermoscope.sh
```

</details>

<details>
<summary><b><code>adb tidak ditemukan</code> / <code>adb not found</code></b></summary>

<br>

ADB belum terpasang atau belum masuk `PATH`. Lihat [Langkah 4](#langkah-4--pasang-adb-di-komputer).

</details>

<details>
<summary><b><code>Tidak ada target ADB</code> / <code>No ADB target</code></b></summary>

<br>

Tidak ada perangkat yang terdeteksi. Hubungkan lewat USB (pastikan Debugging USB aktif), atau masukkan `IP:port` Wireless debugging saat diminta.

</details>

<details>
<summary><b><code>Gagal terhubung ke ...</code></b></summary>

<br>

- Periksa ulang IP dan port. Port koneksi **berbeda** dari port pairing.
- Pastikan perangkat dan komputer berada di jaringan Wi-Fi yang sama.
- Di Android 11+, lakukan pairing terlebih dahulu: `adb pair IP:PORT_PAIRING`.
- Port Wireless debugging dapat berubah setiap fitur dinyalakan ulang. Cek port terbaru di layar perangkat.

</details>

<details>
<summary><b>Status perangkat <code>unauthorized</code> atau <code>offline</code> di <code>adb devices</code></b></summary>

<br>

- **`unauthorized`**: setujui dialog "Izinkan debugging USB?" di layar perangkat. Jika tidak muncul, cabut otorisasi di Opsi pengembang lalu colok ulang kabel.
- **`offline`**: muat ulang server ADB, lalu sambungkan lagi.

```bash
adb kill-server
adb start-server
adb devices
```

</details>

<details>
<summary><b><code>(data batterystats tidak tersedia ...)</code></b></summary>

<br>

Sebagian perangkat membatasi akses ke `dumpsys batterystats`. Bagian laporan lain tetap berjalan normal.

</details>

<details>
<summary><b>Nama aplikasi tampil sebagai nama package (mis. <code>com.example.app</code>)</b></summary>

<br>

Pasang `aapt`/`aapt2` dan `python3` agar nama aplikasi bisa dibaca otomatis. Hasilnya disimpan di cache sehingga eksekusi berikutnya lebih cepat. Tanpa keduanya, ThermoScope tetap bekerja.

</details>

<details>
<summary><b>Apakah perlu root?</b></summary>

<br>

Tidak. ThermoScope memakai perintah ADB standar (`dumpsys`, `top`, `logcat`, `pm`), dan satu-satunya tindakan yang mengubah kondisi aplikasi adalah `am force-stop` di mode `--clean`.

</details>

---

<div align="center">

**ThermoScope** v2.1 · Dibuat untuk membantu menemukan penyebab perangkat panas dengan cepat dan aman.

<sub>Seluruh screenshot pada dokumen ini memakai data simulasi. Hasil pada perangkat Anda akan berbeda.</sub>

</div>
