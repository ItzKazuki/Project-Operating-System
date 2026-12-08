# Pengujian pada Windows

- **Status:** Not Tested Natively (Requires WSL2)

## Catatan Kompatibilitas
Script `src/run_server.sh` dan `src/monitor.sh` ditulis untuk shell **Bash** di lingkungan **Linux** dan tidak dapat dijalankan secara native di Command Prompt atau PowerShell Windows.

Selain itu, `src/monitor.sh` bergantung pada utilitas Linux seperti `ss`, `free`, `df`, dan `ps` dengan flag GNU. Untuk menjalankan proyek ini di Windows, gunakan **WSL2 (Windows Subsystem for Linux)** dengan distribusi Linux (misalnya Ubuntu) yang sudah dilengkapi `python3`, `curl`, `iproute2`, dan `procps`.
