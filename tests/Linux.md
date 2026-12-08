# Pengujian pada Linux

- **Status:** Tested & Passed (T01–T05)
- **Lingkungan:** Linux (`bash`, `python3`, `curl`, `ss` / `iproute2`, `free`, `df`, `ps`)

## Ringkasan
Seluruh skenario pengujian (**T01–T05**) telah dijalankan langsung di lingkungan Linux tanpa hak `root`/`sudo` dan dengan layanan HTTP terikat pada `127.0.0.1:8080`.

Detail hasil aktual dan bukti log tersedia di:
- [tests/test_matrix.md](./test_matrix.md)
- [evidence/test_run_output.txt](../evidence/test_run_output.txt)
- [evidence/server_sanitized.log](../evidence/server_sanitized.log)
- [evidence/monitor_sanitized.log](../evidence/monitor_sanitized.log)
