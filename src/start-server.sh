#!/usr/bin/env bash
set -euo pipefail

host=127.0.0.1
port=${1:-8080}
if [[ ! $port =~ ^[1-9][0-9]{0,4}$ ]] || (( port > 65535 )); then
    printf 'Port harus antara 1 dan 65535.\n' >&2
    exit 2
fi

exec 3>>linuxops-server.log
ready=0
log_status() {
    printf '[%s] STATUS=%s http://%s:%s\n' "$(date '+%FT%T%:z')" "$1" >&3
}

cleanup() {
    trap '' INT TERM
    kill -TERM "$server_pid" 2>/dev/null || true
    wait "$server_pid" 2>/dev/null || true
    if (( ready )); then log_status DOWN; fi
}

python3 -m http.server "$port" --bind "$host" &
server_pid=$!
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Pastikan listener adalah milik Python yang baru dijalankan.
for (( attempt=0; attempt<30; attempt++ )); do
    listeners=$(ss -H -ltnp "sport = :$port")
    if [[ $listeners == *"pid=$server_pid,"* ]]; then
        ready=1
        log_status UP
        printf 'Server UP di http://%s:%s. Tekan Ctrl+C untuk berhenti.\n' "$host" "$port"
        wait "$server_pid"
        exit
    fi
    kill -0 "$server_pid" 2>/dev/null || break
    sleep 0.1
done

printf 'Server gagal siap di port %s.\n' "$port" >&2
exit 1
