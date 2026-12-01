# Selamat Datang di PBL (Project Based Learning) Sistem Operasi Prodi Teknik Informatika Politeknik Negeri Jakarta

## Problem Yang Dihadapi

## Penyelesaian

## Cara Kerja

Jalankan server beserta pemantauan status dan pencatatan request:
```
bash src/linuxops-status-logger.sh --serve
```

Mode `--serve` menjalankan HTTP server pada `127.0.0.1:8080` dengan dokumen dari
`src/docfile`. Status TCP dicatat sebagai `STATUS=UP` atau `STATUS=DOWN`.
Setiap request dicatat beserta kode HTTP mentahnya (misalnya `REQUEST HTTP=200`).
Semua catatan disimpan ke `linuxops-status.log` di direktori tempat perintah
dijalankan. Tekan Ctrl+C untuk menghentikan server; log akan mencatat status
`DOWN`.

Untuk memantau server yang sudah berjalan tanpa menjalankan server baru, jalankan
logger tanpa `--serve`, misalnya:
```
bash src/linuxops-status-logger.sh 127.0.0.1 8080
```