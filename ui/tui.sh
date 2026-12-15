#!/usr/bin/env bash

run_tui() {
    if ! command -v whiptail >/dev/null 2>&1; then
        echo "Hata: whiptail kurulu degil. Kurmak icin: sudo apt install whiptail" >&2
        log_msg "ERROR" "TUI baslatilamadi: whiptail bulunamadi."
        return 1
    fi

    log_msg "INFO" "TUI (whiptail) kipi baslatildi."

    local choice
    while true; do
        choice=$(whiptail --title "Pardus Sistem Bilgi Araci (TUI)" \
            --menu "Bir islem seciniz:" 20 65 10 \
            "1" "Sistem ve Bellek Ozeti" \
            "2" "Disk Kullanimi" \
            "3" "En Cok RAM Kullanan Surecler" \
            "4" "Tam Rapor Olustur ve Kaydet" \
            "5" "Cron Zamanlamasi Ekle" \
            "6" "Cron Zamanlamasini Kaldir" \
            "7" "Cron Durumunu Goruntule" \
	    "8" "Islemci (CPU) Bilgisi" \
	    "9" "Son Log Kayitlari" \
	    "10" "Cikis" \
            3>&1 1>&2 2>&3)

        # Cancel veya ESC basilirsa cik
        if [[ $? -ne 0 ]] || [[ "$choice" == "10" ]]; then
            log_msg "INFO" "TUI kipinden cikis yapildi."
            break
        fi

        case "$choice" in
            1)
                local out
                out="$(get_sys_summary)"
                whiptail --title "Sistem ve Bellek Ozeti" --msgbox "$out" 16 70
                ;;
            2)
                local out
                out="$(get_disk_summary)"
                whiptail --title "Disk Kullanimi" --msgbox "$out" 16 75
                ;;
            3)
                local out
                out="$(get_top_procs)"
                whiptail --title "En Cok RAM Kullanan Surecler" --scrolltext --msgbox "$out" 20 75
                ;;
            4)
                local report_file
                if report_file="$(generate_report)"; then
                    whiptail --title "Rapor Olusturuldu" \
                        --msgbox "Rapor basariyla kaydedildi:\n\n$report_file" 12 70
                else
                    whiptail --title "Hata" --msgbox "Rapor olusturulurken hata olustu!" 10 50
                fi
                ;;
            5)
                local out
                out="$(cron_add 2>&1)"
                whiptail --title "Cron Ekleme" --msgbox "$out" 10 65
                ;;
            6)
                local out
                out="$(cron_remove 2>&1)"
                whiptail --title "Cron Kaldirma" --msgbox "$out" 10 65
                ;;
            7)
                local out
                out="$(cron_status 2>&1)"
                whiptail --title "Cron Durumu" --msgbox "$out" 12 70
                ;;
	    8)
    		local out
    		out="$(get_cpu_summary)"
    		whiptail --title "Islemci (CPU) Bilgisi" --msgbox "$out" 12 70
    		;;
	    9)
    		local out
    		out="$(get_recent_logs)"
    		whiptail --title "Son Log Kayitlari" --scrolltext --msgbox "$out" 20 75
    		;;
        esac
    done
}
