#!/usr/bin/env bash

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Cekirdek fonksiyonlari yukle
# shellcheck source=lib/core.sh
source "${BASE_DIR}/lib/core.sh"

print_help() {
    cat << EOF
Kullanim: ./arac.sh [KIP / SECENEK]

Calisma Kipleri:
  --cli           Sistem, disk ve surec ozetini terminalde gosterir
  --rapor         Tam sistem raporunu dosyaya kaydeder (cron uyumlu)
  --tui           Terminal arayuzunu (whiptail) baslatir
  --gui           Grafik arayuzu (Zenity) baslatir

Cron Yonetimi:
  --cron-ekle     Rapor alma gorevini crontab'a ekler
  --cron-kaldir   Rapor alma gorevini crontab'dan kaldirir
  --cron-durum    Mevcut cron zamanlamasini gosterir

Diger:
  --log	          Son 20 log kaydini gosterir
  --help, -h      Bu yardim mesajini gosterir
EOF
}

# Ayarlari ve bagimliliklari kontrol et
load_config || exit 1
check_dependencies || exit 1

if [[ $# -eq 0 ]]; then
    print_help
    exit 1
fi

case "$1" in
    --cli)
        log_msg "INFO" "CLI ozet kipi calistirildi."
        get_sys_summary
	echo ""
	get_cpu_summary
        echo ""
        get_disk_summary
        echo ""
        get_top_procs
        ;;
    --rapor)
        report_file="$(generate_report)"
        if [[ $? -eq 0 ]]; then
            echo "Rapor kaydedildi: $report_file"
        else
            echo "Hata: Rapor olusturulamadi." >&2
            exit 1
        fi
        ;;
    --cron-ekle)
        cron_add
        ;;
    --cron-kaldir)
        cron_remove
        ;;
    --cron-durum)
        cron_status
        ;;
    --tui)
        if [[ -f "${BASE_DIR}/ui/tui.sh" ]]; then
            # shellcheck source=ui/tui.sh
            source "${BASE_DIR}/ui/tui.sh"
            run_tui
        else
            echo "Hata: TUI modulu (ui/tui.sh) henuz eklenmedi." >&2
            exit 1
        fi
        ;;
    --gui)
        if [[ -f "${BASE_DIR}/ui/gui.sh" ]]; then
            # shellcheck source=ui/gui.sh
            source "${BASE_DIR}/ui/gui.sh"
            run_gui
        else
            echo "Hata: GUI modulu (ui/gui.sh) henuz eklenmedi." >&2
            exit 1
        fi
        ;;
    --log)
	get_recent_logs
	;;
    --help|-h)
        print_help
        ;;
    *)
        echo "Hata: Gecersiz parametre: $1" >&2
        print_help
        exit 1
        ;;
esac
