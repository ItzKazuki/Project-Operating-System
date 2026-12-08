#!/usr/bin/env bash
set -u

BASE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SERVER_SCRIPT="$BASE_DIR/src/server.py"
LOG_DIR="$BASE_DIR/src/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/server.log"

DOWN_LOGGED=0
SERVER_PID=""
TAIL_PID=""

write_log() {
    printf '[%s] %s\n' "$(date '+%F %T')" "$1" | tee -a "$LOG_FILE"
}

cleanup() {
    if [[ "$DOWN_LOGGED" -eq 0 ]]; then
        DOWN_LOGGED=1
        if [[ -n "$SERVER_PID" ]] && kill -0 "$SERVER_PID" 2>/dev/null; then
            kill -TERM "$SERVER_PID" 2>/dev/null
            wait "$SERVER_PID" 2>/dev/null
        fi
        if [[ -n "$TAIL_PID" ]] && kill -0 "$TAIL_PID" 2>/dev/null; then
            kill "$TAIL_PID" 2>/dev/null
            wait "$TAIL_PID" 2>/dev/null
        fi
        write_log "server DOWN"
    fi
}

# Tangkap Ctrl+C (INT), kill <PID> (TERM), maupun saat proses server berhenti (EXIT)
trap 'cleanup; exit 0' INT TERM
trap 'cleanup' EXIT

write_log "server UP"

# Jalankan Python unbuffered (-u) dan arahkan stdout + stderr ke file log
python3 -u "$SERVER_SCRIPT" >> "$LOG_FILE" 2>&1 &
SERVER_PID=$!

# Tampilkan isi log baru secara live di terminal saat demo
tail -n 0 -f "$LOG_FILE" &
TAIL_PID=$!

wait "$SERVER_PID"