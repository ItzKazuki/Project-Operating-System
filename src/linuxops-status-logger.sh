#!/usr/bin/env bash
# Catat perubahan status port TCP dari sudut pandang mesin pemantau.

serve_mode=0
if [[ ${1-} == --serve ]]; then
    if (( $# != 1 )); then
        printf 'Penggunaan: bash %s --serve\n' "${0##*/}" >&2
        exit 2
    fi
    serve_mode=1
    host=127.0.0.1
    port=8080
else
    host=${1:-127.0.0.1}
    port=${2:-8080}
fi
log_file=./linuxops-status.log

if (( ! serve_mode && $# > 2 )) ||
    [[ ! $host =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]{0,252}$ ]] ||
    [[ ! $port =~ ^[1-9][0-9]{0,4}$ ]] || (( port > 65535 )); then
    printf 'Penggunaan: bash %s [hostname atau IPv4] [port 1-65535]\n' "${0##*/}" >&2
    exit 2
fi

if (( ! serve_mode )) && ! command -v timeout >/dev/null; then
    printf 'Perintah timeout diperlukan.\n' >&2
    exit 1
fi

if ! exec 3>>"$log_file"; then
    printf 'Gagal membuka %s.\n' "$log_file" >&2
    exit 1
fi

log_entry() {
    printf '%s\n' "$1" >&3 || return 1
    printf '%s\n' "$1"
}

log_server_output() {
    local fifo=$1 line timestamp http_status_re='"[[:space:]]([0-9]{3})[[:space:]]'
    while IFS= read -r line; do
        timestamp=$(date '+%FT%T%z') || return 1
        if [[ $line =~ $http_status_re ]]; then
            log_entry "[$timestamp] REQUEST HTTP=${BASH_REMATCH[1]} $line" || return 1
        else
            log_entry "[$timestamp] SERVER_LOG $line" || return 1
        fi
    done < "$fifo"
}

server_cleanup() {
    local server_result
    trap - EXIT INT TERM
    if [[ -n ${server_pid:-} ]]; then
        log_entry "[$(date '+%FT%T%z')] SERVER=STOPPING $host:$port" || true
        if kill -0 "$server_pid" 2>/dev/null; then
            kill -TERM "$server_pid" || {
                printf 'Gagal menghentikan proses server %s.\n' "$server_pid" >&2
            }
        fi
        wait "$server_pid"
        server_result=$?
        server_pid=
        if [[ -n ${reader_pid:-} ]]; then
            wait "$reader_pid" || {
                printf 'Gagal mencatat seluruh output server.\n' >&2
            }
            reader_pid=
        fi
        log_entry "[$(date '+%FT%T%z')] STATUS=DOWN $host:$port" || true
        log_entry "[$(date '+%FT%T%z')] SERVER=DOWN $host:$port exit=$server_result" || true
    fi
    if [[ -n ${server_temp_dir:-} ]]; then
        rm -f -- "$server_temp_dir/server-output"
        rmdir -- "$server_temp_dir"
        server_temp_dir=
    fi
}

record_server_exit() {
    local server_result
    wait "$server_pid"
    server_result=$?
    if [[ -n ${reader_pid:-} ]]; then
        wait "$reader_pid" || {
            printf 'Gagal mencatat seluruh output server.\n' >&2
        }
    fi
    server_pid=
    reader_pid=
    log_entry "[$(date '+%FT%T%z')] STATUS=DOWN $host:$port" || return 1
    log_entry "[$(date '+%FT%T%z')] SERVER=DOWN $host:$port exit=$server_result"
}

server_mode() {
    local script_dir doc_dir fifo
    local previous_status= status probe_result server_result startup_attempts=0

    server_pid=
    reader_pid=
    server_temp_dir=
    if ! command -v python3 >/dev/null 2>&1; then
        printf 'Perintah python3 diperlukan untuk menjalankan server.\n' >&2
        return 1
    fi
    script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) || return 1
    doc_dir=$script_dir/docfile
    if [[ ! -d $doc_dir ]]; then
        printf 'Direktori dokumen tidak ditemukan: %s\n' "$doc_dir" >&2
        return 1
    fi
    if bash -c 'exec 4<>"/dev/tcp/$1/$2"' bash "$host" "$port" 2>/dev/null; then
        log_entry "[$(date '+%FT%T%z')] SERVER=ERROR $host:$port reason=port-in-use" || true
        printf 'Port %s sudah menerima koneksi; server tidak dijalankan.\n' "$port" >&2
        return 1
    else
        probe_result=$?
        if (( probe_result != 1 )); then
            printf 'Pemeriksaan TCP gagal dijalankan (exit %s).\n' "$probe_result" >&2
            return 1
        fi
    fi
    server_temp_dir=$(mktemp -d) || return 1
    fifo=$server_temp_dir/server-output
    if ! mkfifo "$fifo"; then
        rmdir -- "$server_temp_dir"
        server_temp_dir=
        return 1
    fi
    trap server_cleanup EXIT

    log_server_output "$fifo" &
    reader_pid=$!
    log_entry "[$(date '+%FT%T%z')] SERVER=STARTING $host:$port directory=$doc_dir" || return 1
    python3 -m http.server "$port" --bind "$host" --directory "$doc_dir" \
        >"$fifo" 2>&1 &
    server_pid=$!
    trap 'exit 0' INT TERM

    printf 'Server berjalan di http://%s:%s/ . Log status dan request: %s\n' \
        "$host" "$port" "$log_file"
    printf 'Tekan Ctrl+C untuk menghentikan server.\n'

    while (( startup_attempts < 20 )); do
        if bash -c 'exec 4<>"/dev/tcp/$1/$2"' bash "$host" "$port" 2>/dev/null; then
            if kill -0 "$server_pid" 2>/dev/null; then
                status=UP
                break
            fi
        else
            probe_result=$?
            if (( probe_result != 1 )); then
                printf 'Pemeriksaan TCP gagal dijalankan (exit %s).\n' "$probe_result" >&2
                return 1
            fi
        fi
        startup_attempts=$((startup_attempts + 1))
        sleep 0.1
    done
    if ! kill -0 "$server_pid" 2>/dev/null; then
        record_server_exit || return 1
        return 1
    fi
    status=${status:-DOWN}
    log_entry "[$(date '+%FT%T%z')] STATUS=$status $host:$port" || return 1
    previous_status=$status

    while true; do
        if ! kill -0 "$server_pid" 2>/dev/null; then
            record_server_exit || return 1
            return 1
        fi

        if bash -c 'exec 4<>"/dev/tcp/$1/$2"' bash "$host" "$port" 2>/dev/null; then
            status=UP
        else
            probe_result=$?
            case "$probe_result" in
                1) status=DOWN ;;
                *)
                    printf 'Pemeriksaan TCP gagal dijalankan (exit %s).\n' "$probe_result" >&2
                    return 1
                    ;;
            esac
        fi

        if [[ $status != "$previous_status" ]]; then
            log_entry "[$(date '+%FT%T%z')] STATUS=$status $host:$port" || return 1
            previous_status=$status
        fi
        sleep 1
    done
}

if (( serve_mode )); then
    server_mode
    exit $?
fi

trap 'exit 0' INT TERM
printf 'Memantau %s:%s. Log di %s. Tekan Ctrl+C untuk berhenti.\n' "$host" "$port" "$log_file"

previous_status=
while true; do
    # /dev/tcp milik Bash. Argumen diteruskan terpisah dari kode shell.
    timeout 1s bash -c 'exec 4<>"/dev/tcp/$1/$2"' bash "$host" "$port" 2>/dev/null
    probe_result=$?
    case "$probe_result" in
        0) status=UP ;;
        1|124) status=DOWN ;;
        *)
            printf 'Pemeriksaan TCP gagal dijalankan (exit %s).\n' "$probe_result" >&2
            exit 1
            ;;
    esac

    if [[ $status != "$previous_status" ]]; then
        timestamp=$(date '+%FT%T%:z') || exit 1
        printf -v entry '[%s] STATUS=%s %s:%s' "$timestamp" "$status" "$host" "$port"
        printf '%s\n' "$entry" >&3 || exit 1
        printf '%s\n' "$entry"
        previous_status=$status
    fi

    sleep 1
done
