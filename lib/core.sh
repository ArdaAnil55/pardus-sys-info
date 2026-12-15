#!/usr/bin/env bash

# Proje kok dizinini belirle
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYSPROBE_BIN="${BASE_DIR}/bin/sysprobe"
CONFIG_FILE="${BASE_DIR}/config/arac.conf"

# 1. Ayar dosyasini yukleme
load_config() {
    if [[ ! -f "$CONFIG_FILE" ]]; then
        echo "Hata: Ayar dosyasi bulunamadi: $CONFIG_FILE" >&2
        return 1
    fi
    # shellcheck source=../config/arac.conf
    source "$CONFIG_FILE"

    LOG_PATH="${BASE_DIR}/${LOG_FILE}"
    REPORT_PATH="${BASE_DIR}/${REPORT_DIR}"

    mkdir -p "$(dirname "$LOG_PATH")" "$REPORT_PATH"
}

# 2. Tarih bilgisiyle log yazma (>> kullanimi)
log_msg() {
    local level="$1"
    local message="$2"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    echo "[$timestamp] [$level] $message" >> "$LOG_PATH"
}

# 3. Bagimlilik ve C binary kontrolu (Dizi + for dongusu + hata kontrolu)
check_dependencies() {
    local deps=("gcc" "make" "awk" "grep" "sort" "head")
    local missing=()

    for cmd in "${deps[@]}"; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            missing+=("$cmd")
        fi
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        local msg="Eksik bagimliliklar: ${missing[*]}"
        echo "Hata: $msg" >&2
        log_msg "ERROR" "$msg"
        return 1
    fi

    # C araci derlenmemisse otomatik derlemeyi dene
    if [[ ! -x "$SYSPROBE_BIN" ]]; then
        log_msg "INFO" "sysprobe bulunamadi, make ile derleniyor..."
        if ! make -C "$BASE_DIR" >> "$LOG_PATH" 2>> "$LOG_PATH"; then
            echo "Hata: sysprobe derlenemedi. Detaylar icin $LOG_PATH dosyasina bakin." >&2
            log_msg "ERROR" "sysprobe derleme hatasi."
            return 1
        fi
    fi

    return 0
}

# 4. Sistem ve bellek ozetini C aracindan okuyup isleme (Regex + if esik kontrolu)
get_sys_summary() {
    local raw_out
    if ! raw_out="$("$SYSPROBE_BIN" --sys 2>> "$LOG_PATH")"; then
        echo "Hata: Sistem bilgileri alinamadi." >&2
        log_msg "ERROR" "sysprobe --sys calistirilamadi."
        return 1
    fi

    local hostname kernel arch ram_total ram_used ram_pct load_1m procs
    hostname=$(echo "$raw_out" | grep -E '^HOSTNAME=' | cut -d'=' -f2)
    kernel=$(echo "$raw_out"   | grep -E '^KERNEL='   | cut -d'=' -f2)
    arch=$(echo "$raw_out"     | grep -E '^ARCH='     | cut -d'=' -f2)
    ram_total=$(echo "$raw_out"| grep -E '^RAM_TOTAL_MB=' | cut -d'=' -f2)
    ram_used=$(echo "$raw_out" | grep -E '^RAM_USED_MB='  | cut -d'=' -f2)
    ram_pct=$(echo "$raw_out"  | grep -E '^RAM_USAGE_PCT='| cut -d'=' -f2)
    load_1m=$(echo "$raw_out"  | grep -E '^LOAD_1M='      | cut -d'=' -f2)
    procs=$(echo "$raw_out"    | grep -E '^PROCS_TOTAL='  | cut -d'=' -f2)

    echo "=== SISTEM VE BELLEK OZETI ==="
    echo "Sunucu Adi   : $hostname"
    echo "Cekirdek     : $kernel ($arch)"
    echo "RAM Kullanimi: ${ram_used} MB / ${ram_total} MB (%${ram_pct})"
    echo "Yuk (1 dk)   : $load_1m | Toplam Surec: $procs"

    # Tam sayi karsilastirmasi icin ondalik kismi kes
    local ram_int="${ram_pct%.*}"
    if [[ "$ram_int" -ge "$RAM_WARN_THRESHOLD" ]]; then
        echo "[UYARI] RAM kullanimi esik degerini (%${RAM_WARN_THRESHOLD}) asti!"
        log_msg "WARN" "Yuksek RAM kullanimi tespit edildi: %${ram_pct}"
    fi
}

# 5. Disk ozetini TARGET_DISKS dizisi uzerinden toplama
get_disk_summary() {
    echo "=== DISK KULLANIMI ==="
    for mount_point in "${TARGET_DISKS[@]}"; do
        if [[ ! -d "$mount_point" ]]; then
            log_msg "WARN" "Atlandi, dizin bulunamadi: $mount_point"
            continue
        fi

        local raw_out
        if ! raw_out="$("$SYSPROBE_BIN" --disk "$mount_point" 2>> "$LOG_PATH")"; then
            log_msg "ERROR" "Disk bilgisi alinamadi: $mount_point"
            continue
        fi

        local total used free pct
        total=$(echo "$raw_out" | grep -E '^DISK_TOTAL_GB=' | cut -d'=' -f2)
        used=$(echo "$raw_out"  | grep -E '^DISK_USED_GB='  | cut -d'=' -f2)
        free=$(echo "$raw_out"  | grep -E '^DISK_FREE_GB='  | cut -d'=' -f2)
        pct=$(echo "$raw_out"   | grep -E '^DISK_USAGE_PCT='| cut -d'=' -f2)

        printf "%-10s : %6s GB / %6s GB (Bos: %6s GB, %%%s)\n" \
            "$mount_point" "$used" "$total" "$free" "$pct"

        local disk_int="${pct%.*}"
        if [[ "$disk_int" -ge "$DISK_WARN_THRESHOLD" ]]; then
            echo "[UYARI] $mount_point disk dolulugu esigi (%${DISK_WARN_THRESHOLD}) asti!"
            log_msg "WARN" "Yuksek disk dolulugu ($mount_point): %${pct}"
        fi
    done
}

# 6. En cok RAM kullanan surecleri 4 komutlu pipe zinciri ve regex ile listeleme
get_top_procs() {
    echo "=== EN COK RAM KULLANAN ILK ${TOP_PROC_COUNT} SUREC ==="
    printf "%-8s %-6s %-12s %s\n" "PID" "DURUM" "RAM (KB)" "SUREC ADI"

    "$SYSPROBE_BIN" --proc 2>> "$LOG_PATH" \
        | grep -E '^[0-9]+\|' \
        | sort -t'|' -k3 -rn \
        | head -n "$TOP_PROC_COUNT" \
        | awk -F'|' '{printf "%-8s %-6s %-12s %s\n", $1, $2, $3, $4}'
}

# 7. Tam sistem raporu uretip dosyaya kaydetme
generate_report() {
    local report_file="${REPORT_PATH}/rapor_$(date '+%Y%m%d_%H%M%S').txt"
    {
        echo "PARDUS SISTEM BILGI RAPORU"
        echo "Tarih: $(date '+%Y-%m-%d %H:%M:%S')"
        echo "----------------------------------------"
        get_sys_summary
        echo ""
        get_disk_summary
        echo ""
        get_top_procs
    } > "$report_file" 2>> "$LOG_PATH"

    if [[ $? -eq 0 ]]; then
        log_msg "INFO" "Rapor olusturuldu: $report_file"
        echo "$report_file"
        return 0
    else
        log_msg "ERROR" "Rapor olusturulamadi: $report_file"
        return 1
    fi
}

# 8. Cron zamanlama yonetimi (ekleme, kaldirma, durum)
CRON_TAG="# PARDUS_SYS_INFO_CRON"

cron_status() {
    if ! command -v crontab >/dev/null 2>&1; then
        echo "Hata: crontab komutu bulunamadi." >&2
        return 1
    fi

    if crontab -l 2>/dev/null | grep -q "$CRON_TAG"; then
        echo "Cron durumu: AKTIF"
        crontab -l 2>/dev/null | grep "$CRON_TAG"
        return 0
    else
        echo "Cron durumu: PASIF"
        return 1
    fi
}

cron_add() {
    if ! command -v crontab >/dev/null 2>&1; then
        echo "Hata: crontab komutu bulunamadi." >&2
        log_msg "ERROR" "crontab komutu bulunamadi."
        return 1
    fi

    local job="${CRON_SCHEDULE} ${BASE_DIR}/arac.sh --rapor >/dev/null 2>&1 ${CRON_TAG}"
    local current_cron
    current_cron="$(crontab -l 2>/dev/null | grep -v "$CRON_TAG" || true)"

    {
        if [[ -n "$current_cron" ]]; then
            echo "$current_cron"
        fi
        echo "$job"
    } | crontab - 2>> "$LOG_PATH"

    if [[ $? -eq 0 ]]; then
        log_msg "INFO" "Cron gorevi eklendi: $CRON_SCHEDULE"
        echo "Cron gorevi eklendi ($CRON_SCHEDULE)."
        return 0
    else
        log_msg "ERROR" "Cron gorevi eklenemedi."
        echo "Hata: Cron gorevi eklenemedi." >&2
        return 1
    fi
}

cron_remove() {
    if ! command -v crontab >/dev/null 2>&1; then
        echo "Hata: crontab komutu bulunamadi." >&2
        return 1
    fi

    if ! crontab -l 2>/dev/null | grep -q "$CRON_TAG"; then
        echo "Kaldirilacak aktif bir cron gorevi bulunamadi."
        return 0
    fi

    crontab -l 2>/dev/null | grep -v "$CRON_TAG" | crontab - 2>> "$LOG_PATH"
    if [[ $? -eq 0 ]]; then
        log_msg "INFO" "Cron gorevi kaldirildi."
        echo "Cron gorevi basariyla kaldirildi."
        return 0
    else
        log_msg "ERROR" "Cron gorevi kaldirilamadi."
        echo "Hata: Cron gorevi kaldirilamadi." >&2
        return 1
    fi
}

# 9. Islemci (CPU) ozetini C aracindan okuma
get_cpu_summary() {
    local raw_out
    if ! raw_out="$("$SYSPROBE_BIN" --cpu 2>> "$LOG_PATH")"; then
        echo "Hata: Islemci bilgileri alinamadi." >&2
        log_msg "ERROR" "sysprobe --cpu calistirilamadi."
        return 1
    fi

    local model cores mhz
    model=$(echo "$raw_out" | grep -E '^CPU_MODEL=' | cut -d'=' -f2-)
    cores=$(echo "$raw_out" | grep -E '^CPU_CORES=' | cut -d'=' -f2)
    mhz=$(echo "$raw_out"   | grep -E '^CPU_MHZ='   | cut -d'=' -f2)

    echo "=== ISLEMCI (CPU) BILGISI ==="
    echo "Model          : $model"
    echo "Mantiksal Cek. : $cores"
    echo "Frekans        : ${mhz} MHz"
}

# 10. Son 20 log kaydini goruntuleme
get_recent_logs() {
    echo "=== SON 20 LOG KAYDI ==="
    if [[ ! -f "$LOG_PATH" ]]; then
        echo "Henuz log kaydi bulunmuyor."
        return 0
    fi
    tail -n 20 "$LOG_PATH"
}
