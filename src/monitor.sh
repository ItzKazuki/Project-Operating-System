#!/usr/bin/env bash
set -u
BASE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="$BASE_DIR/src/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/monitor_$(date +%F).log"
URL="${URL:-http://127.0.0.1:8080/health}"

{
  printf '\n=== %s ===\n' "$(date '+%F %T %Z')"
  printf '[Host] '; hostname
  printf '\n[Beban sistem]\n'; uptime
  printf '\n[Memori]\n'; free -h
  printf '\n[Penyimpanan proyek]\n'; df -h "$BASE_DIR"
  printf '\n[Port TCP LISTEN]\n'; ss -lnt | head -n 12
  printf '\n[5 proses CPU teratas]\n'
  ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 6

  # Tambahan opsional: cek proses layanan walaupun CPU 0%
  printf '\n[Proses layanan target]\n'
  pgrep -af "server\.py|run_server\.sh" || echo "Tidak ada proses layanan yang berjalan"

  printf '\n[HTTP health-check]\n'
  # Cek status HTTP dari server menggunakan curl, eksekusi ke /health
  if CODE=$(curl --noproxy '*' -sS -o /dev/null -w '%{http_code}' --max-time 3 "$URL" 2>/dev/null); then
    if [[ "$CODE" == "200" ]]; then
      echo "STATUS: OK (HTTP $CODE)"
    else
      echo "STATUS: WARNING (HTTP $CODE)"
    fi
  else
    echo "STATUS: DOWN (tidak dapat terhubung)"
  fi

  printf '\n[5 log server terakhir]\n'
  if [[ -f "$LOG_DIR/server.log" ]]; then
    tail -n 5 "$LOG_DIR/server.log"
  else
    echo "File server.log belum tersedia"
  fi
} | tee -a "$LOG_FILE"