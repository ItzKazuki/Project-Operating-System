#!/usr/bin/env bash
# LinuxOps Monitor. Jalankan dengan Bash di Linux.

export LC_ALL=C
log_file=./linuxops-monitor.log

valid_port() {
    [[ $1 =~ ^[1-9][0-9]{0,4}$ ]] && (( $1 <= 65535 ))
}

configure_target() {
    local new_host new_port

    printf 'Host [127.0.0.1]: '
    IFS= read -r new_host || return 2
    new_host=${new_host:-127.0.0.1}
    if [[ ! $new_host =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]{0,252}$ ]]; then
        printf 'Masukkan hostname atau alamat IPv4 saja.\n'
        return 1
    fi

    printf 'Port layanan [8080]: '
    IFS= read -r new_port || return 2
    new_port=${new_port:-8080}
    if ! valid_port "$new_port"; then
        printf 'Port harus antara 1 dan 65535.\n'
        return 1
    fi

    host=$new_host
    port=$new_port
}

require_command() {
    if ! command -v "$1" >/dev/null 2>&1; then
        printf 'Perintah %s diperlukan untuk pemeriksaan ini.\n' "$1" >&2
        return 1
    fi
}

check_ping() {
    require_command ping || return
    if ! ping -c 3 -W 2 -- "$host"; then
        printf 'Ping gagal. Host mungkin tidak merespons ICMP.\n'
        return 1
    fi
}

check_tcp() {
    require_command timeout || return
    if timeout 4s bash -c 'exec 3<>"/dev/tcp/$1/$2"' bash "$host" "$port"; then
        printf 'TCP %s:%s menerima koneksi.\n' "$host" "$port"
    else
        printf 'Gagal membuka koneksi TCP ke %s:%s.\n' "$host" "$port"
        return 1
    fi
}

check_http() {
    local scheme path code
    require_command curl || return

    printf 'Protokol http/https [http]: '
    IFS= read -r scheme || return
    scheme=${scheme:-http}
    case "$scheme" in
        http|https) ;;
        *) printf 'Pilih http atau https.\n'; return 1 ;;
    esac

    printf 'Path [/]: '
    IFS= read -r path || return
    path=${path:-/}
    if [[ $path != /* || $path =~ [[:cntrl:][:space:]] ]]; then
        printf 'Path harus diawali / dan tanpa spasi.\n'
        return 1
    fi

    if ! code=$(curl --globoff --noproxy '*' --silent --show-error --max-time 5 \
        --output /dev/null --write-out '%{http_code}' -- "${scheme}://${host}:${port}${path}"); then
        printf 'Gagal mendapatkan respons HTTP.\n'
        return 1
    fi
    printf '%s://%s:%s%s -> HTTP %s\n' "$scheme" "$host" "$port" "$path" "$code"
}

# Kedua fungsi ini bisa dijalankan di Linux lokal atau dikirim ke Bash via SSH.
list_listeners() {
    local port=$1 rows
    require_command ss || return
    rows=$(ss -H -ltnp "sport = :$port") || return
    if [[ -z $rows ]]; then
        printf 'Tidak ada listener TCP pada port %s.\n' "$port"
        return 1
    fi
    printf 'Listener TCP pada port %s (semua alamat bind)\n' "$port"
    printf '%s\n' "$rows"
    printf 'Nama dan PID ditampilkan jika akun punya akses melihat prosesnya.\n'
}

show_resources() {
    local command
    for command in uptime vmstat free df ps; do
        require_command "$command" || return
    done

    printf '\nUptime dan load average\n'
    uptime
    printf '\nCPU sistem (sampel 1 detik, id = %% idle)\n'
    vmstat -y 1 1
    printf '\nMemori dan swap\n'
    free -h
    printf '\nPenggunaan disk untuk filesystem /\n'
    df -h /
    printf '\n10 proses teratas menurut %%CPU (rata-rata selama proses berjalan)\n'
    ps -eo pid,user,stat,pcpu,pmem,comm --sort=-pcpu | sed -n '1,11p'
}

inspect_host() {
    local action=$1 ssh_user ssh_port
    if [[ $host == localhost || $host == 127.0.0.1 ]]; then
        "$action" "$port"
        return
    fi

    require_command ssh || return
    printf 'User SSH (kosong untuk batal): '
    IFS= read -r ssh_user || return
    [[ -n $ssh_user ]] || return 1
    if [[ ! $ssh_user =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]]; then
        printf 'Nama user SSH tidak valid.\n'
        return 1
    fi
    printf 'Port SSH [22]: '
    IFS= read -r ssh_port || return
    ssh_port=${ssh_port:-22}
    if ! valid_port "$ssh_port"; then
        printf 'Port SSH harus antara 1 dan 65535.\n'
        return 1
    fi

    # Kirim definisi fungsi dan satu aksi tetap. Port sudah divalidasi.
    {
        printf 'export LC_ALL=C\n'
        declare -f require_command "$action"
        printf '%s %s\n' "$action" "$port"
    } | ssh -o ConnectTimeout=5 -p "$ssh_port" -l "$ssh_user" -- "$host" bash -s
}

run_check() {
    local label=$1 output_file result
    shift

    output_file=$(mktemp) || return
    # Prompt input tetap tampil di terminal ketika output pemeriksaan dicatat.
    "$@" 2>&1 | tee "$output_file"
    result=${PIPESTATUS[0]}
    {
        printf '\n[%s] %s | target=%s:%s | exit=%s\n' \
            "$(date '+%F %T %z')" "$label" "$host" "$port" "$result"
        cat -- "$output_file"
    } >> "$log_file" || printf 'Gagal menyimpan log.\n' >&2
    rm -f -- "$output_file"
}

host=127.0.0.1
port=8080
printf '=== LINUXOPS MONITOR ===\n'
while true; do
    configure_target
    case $? in
        0) break ;;
        2) exit 0 ;;
    esac
done

while true; do
    printf '\n=== LINUXOPS MONITOR | %s:%s ===\n' "$host" "$port"
    printf '%s\n' \
        '1. Ping host' \
        '2. Cek koneksi TCP ke port layanan' \
        '3. Cek respons HTTP/HTTPS' \
        '4. Cari proses yang mendengarkan di port layanan' \
        '5. Lihat CPU, memori, disk, dan proses teratas' \
        '6. Lihat log terakhir' \
        '7. Ubah host dan port' \
        '0. Keluar'
    printf 'Pilih menu: '
    IFS= read -r choice || break

    case "$choice" in
        1) run_check Ping check_ping ;;
        2) run_check TCP check_tcp ;;
        3) run_check HTTP check_http ;;
        4) run_check Listener inspect_host list_listeners ;;
        5) run_check 'Sumber daya' inspect_host show_resources ;;
        6)
            if [[ -f $log_file ]]; then
                tail -n 20 -- "$log_file"
            else
                printf 'Belum ada log.\n'
            fi
            ;;
        7) configure_target ;;
        0) break ;;
        *) printf 'Pilihan tidak tersedia.\n' ;;
    esac
done
