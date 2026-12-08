# LinuxOps System Monitor — PBL Sistem Operasi (PNJ)

Proyek **LinuxOps System Monitor** untuk mata kuliah Sistem Operasi, Program Studi D4 Teknik Informatika, Politeknik Negeri Jakarta (Pertemuan 15).

## Problem Yang Dihadapi
Pada lingkungan sistem operasi Linux, pemantauan kondisi layanan lokal (seperti HTTP server) dan sumber daya sistem (CPU, memori, disk, port TCP) sering dilakukan secara terpisah dan manual. Tanpa pencatatan otomatis yang terstruktur, sulit membuktikan apakah layanan benar-benar berjalan, menangani kegagalan (`DOWN`), atau pulih kembali.

## Penyelesaian
Proyek ini menyediakan dua komponen utama berbasis Linux:
1. **Layanan HTTP Lokal (`src/run_server.sh` & `src/server.py`)**: Menjalankan server HTTP lokal pada `127.0.0.1:8080` dengan endpoint `/health` serta mencatat status siklus hidup (`server UP`, setiap request HTTP, dan `server DOWN` saat menerima `SIGINT`/`SIGTERM`) ke `src/logs/server.log`.
2. **Script Monitoring OS (`src/monitor.sh`)**: Mengambil snapshot metrik OS (`hostname`, `uptime`, `free -h`, `df -h`, `ss -lnt`, `ps`) serta melakukan HTTP health-check ke `/health`, lalu menyimpannya secara *append* ke `src/logs/monitor_YYYY-MM-DD.log`.

## Prasyarat & Dependensi
- Sistem operasi **Linux** (atau **WSL2** pada Windows / VM Linux pada macOS).
- Utilitas: `bash`, `python3`, `curl`, `ss` (`iproute2`), `free`, `df`, `ps` (`procps`).
- Tidak memerlukan hak `root` atau `sudo`.

## Struktur Proyek
```text
.
├── README.md
├── src/
│   ├── run_server.sh      # Wrapper & logger server HTTP (127.0.0.1:8080)
│   ├── server.py          # Server HTTP lokal dengan endpoint /health
│   ├── monitor.sh         # Script monitoring metrik OS & health-check
│   └── logs/              # Direktori log server & monitoring harian
├── tests/
│   ├── test_matrix.md     # Matriks pengujian (T01–T05) & analisis hasil
│   ├── Linux.md           # Status pengujian pada Linux
│   ├── Macos.md           # Catatan kompatibilitas macOS
│   └── Windows.md         # Catatan kompatibilitas Windows (WSL2)
└── evidence/
    ├── server_sanitized.log
    ├── monitor_sanitized.log
    └── test_run_output.txt
```

## Cara Kerja & Eksekusi Script

### 1. Cek Ketersediaan Package & Izin Eksekusi
Pastikan seluruh dependensi tersedia sebelum menjalankan script:
```bash
command -v bash python3 curl ss free df ps
```
Jika ada perintah yang tidak ditemukan, pasang atau gunakan lingkungan Linux/VM yang sudah memiliki paket tersebut (`iproute2` untuk `ss`, `procps` untuk `free`/`ps`).

Selanjutnya, beri izin eksekusi pada script:
```bash
chmod +x src/run_server.sh src/monitor.sh
```

### 2. Menjalankan Layanan HTTP Lokal (Terminal A)
```bash
./src/run_server.sh
```
Layanan akan berjalan pada `http://127.0.0.1:8080` dan mencatat `server UP` ke `src/logs/server.log`.

### 3. Verifikasi & Monitoring (Terminal B)
Cek port listening dan endpoint `/health`:
```bash
ss -lnt | grep ':8080'
curl --noproxy '*' -i http://127.0.0.1:8080/health
```
Jalankan script monitoring:
```bash
./src/monitor.sh
```
Hasil metrik OS dan status health-check (`STATUS: OK (HTTP 200)`, `STATUS: WARNING (HTTP 404)`, atau `STATUS: DOWN (tidak dapat terhubung)`) akan tampil di terminal dan tersimpan ke `src/logs/monitor_YYYY-MM-DD.log`.

### 4. Menghentikan Layanan
Tekan `Ctrl+C` pada Terminal A, atau kirim sinyal `SIGTERM` ke PID proses `run_server.sh`:
```bash
kill -TERM <PID>
```
Script akan otomatis mencatat `server DOWN` ke `src/logs/server.log`. *(Jangan gunakan `killall` agar tidak menghentikan proses lain).*

## Hasil Test
Seluruh skenario pengujian (**T01–T05**: normal, append log, edge case HTTP 404, server mati/gagal, dan pemulihan) telah dijalankan dan **lulus**.
- Matriks & analisis lengkap: [tests/test_matrix.md](tests/test_matrix.md)
- Bukti log tersanitasi: [evidence/test_run_output.txt](evidence/test_run_output.txt), [evidence/server_sanitized.log](evidence/server_sanitized.log), [evidence/monitor_sanitized.log](evidence/monitor_sanitized.log)

## Known Issues & Batasan
- Layanan hanya di-bind ke `127.0.0.1:8080` untuk demonstrasi lokal dan bukan untuk deployment produksi.
- Script `src/monitor.sh` bergantung pada utilitas GNU/Linux (`ss`, `free`, `ps --sort`), sehingga tidak berjalan secara native di macOS maupun Windows tanpa VM/WSL2 (lihat [tests/Macos.md](tests/Macos.md) dan [tests/Windows.md](tests/Windows.md)).
