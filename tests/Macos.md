# Pengujian pada macOS

- **Status:** Not Tested Natively (Unsupported without Linux environment)

## Catatan Kompatibilitas
Proyek **LinuxOps System Monitor** menggunakan utilitas spesifik Linux pada `src/monitor.sh`, antara lain:
- `ss -lnt` (tidak tersedia secara default di macOS; alternatifnya `lsof` atau `netstat`).
- `free -h` (tidak tersedia secara default di macOS; alternatifnya `vm_stat`).
- `ps -eo ... --sort=-%cpu` (flag `--sort` milik GNU `ps` tidak didukung oleh BSD `ps` di macOS).

Untuk menjalankan proyek ini di macOS, disarankan menggunakan **VM Linux** atau **Docker container** berbasis Linux.
