#!/usr/bin/env bash

run_gui() {
    if ! command -v zenity >/dev/null 2>&1; then
        echo "Hata: zenity kurulu degil. Kurmak icin: sudo apt install zenity" >&2
        log_msg "ERROR" "GUI baslatilamadi: zenity bulunamadi."
        return 1
    fi

    if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
        echo "Hata: Grafik oturumu (DISPLAY/WAYLAND_DISPLAY) bulunamadi." >&2
        log_msg "ERROR" "GUI baslatilamadi: grafik oturumu yok."
        return 1
    fi

    log_msg "INFO" "GUI (Zenity) kipi baslatildi."

    local choice
    while true; do
        choice=$(zenity --list \
            --title="Pardus Sistem Bilgi Araci (GUI)" \
            --text="Yapmak istediginiz islemi seciniz:" \
            --column="No" --column="Islem" \
            --width=420 --height=360 \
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
            2>/dev/null)

        # Pencere kapatilirsa, Iptal'e basilirsa veya Cikis secilirse donguden cik
        if [[ $? -ne 0 ]] || [[ -z "$choice" ]] || [[ "$choice" == "10" ]]; then
            log_msg "INFO" "GUI kipinden cikis yapildi."
            break
        fi

        case "$choice" in
            1)
                get_sys_summary | zenity --text-info \
                    --title="Sistem ve Bellek Ozeti" \
                    --font="Monospace 10" \
                    --width=620 --height=320 2>/dev/null
                ;;
            2)
                get_disk_summary | zenity --text-info \
                    --title="Disk Kullanimi" \
                    --font="Monospace 10" \
                    --width=680 --height=300 2>/dev/null
                ;;
            3)
                get_top_procs | zenity --text-info \
                    --title="En Cok RAM Kullanan Surecler" \
                    --font="Monospace 10" \
                    --width=680 --height=420 2>/dev/null
                ;;
            4)
                local report_file
                if report_file="$(generate_report)"; then
                    zenity --info \
                        --title="Rapor Olusturuldu" \
                        --text="Rapor basariyla kaydedildi:\n\n${report_file}" \
                        --width=450 2>/dev/null
                else
                    zenity --error \
                        --title="Hata" \
                        --text="Rapor olusturulurken hata olustu!" \
                        --width=350 2>/dev/null
                fi
                ;;
            5)
                local out
                out="$(cron_add 2>&1)"
                zenity --info --title="Cron Ekleme" --text="$out" --width=420 2>/dev/null
                ;;
            6)
                local out
                out="$(cron_remove 2>&1)"
                zenity --info --title="Cron Kaldirma" --text="$out" --width=420 2>/dev/null
                ;;
            7)
                local out
                out="$(cron_status 2>&1)"
                zenity --info --title="Cron Durumu" --text="$out" --width=500 2>/dev/null
                ;;
	    8)
    		get_cpu_summary | zenity --text-info \
        	--title="Islemci (CPU) Bilgisi" \
        	--font="Monospace 10" \
        	--width=600 --height=240 2>/dev/null
    		;;
	    9)
    		get_recent_logs | zenity --text-info \
        	--title="Son Log Kayitlari" \
        	--font="Monospace 10" \
        	--width=700 --height=400 2>/dev/null
    		;;
        esac
    done
}
