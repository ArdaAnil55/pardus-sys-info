# Pardus C Destekli Sistem Bilgi Aracı (`pardus-sys-info`)

**BLM0365 Linux Araçları ve Kabuk Programlama** dersi kapsamında, yerli işletim sistemi **PARDUS** için geliştirilmiş; C dilinde yazılmış sistem çağrısı tabanlı bir çekirdek araç (`sysprobe`) ile Bash kabuk programlama ve üç farklı kullanıcı arayüzünü (**CLI**, **TUI**, **GUI**) birleştiren sistem bilgi ve raporlama aracıdır.

## Tanıtım Videosu

Kurulum adımlarını ve üç çalışma kipinin (CLI, TUI, GUI) kullanımını gösteren sesli anlatımlı YouTube videosu:
* **YouTube Bağlantısı:** `[YouTube video linkini buraya ekle]`

---

## Özellikler

* **C Çekirdek Aracı (`src/sysprobe.c`):** Dış kabuk komutlarına bağımlı kalmadan doğrudan Linux sistem çağrıları (`uname`, `sysinfo`, `statvfs`) ve `/proc` dosya sistemi (`/proc/<pid>/status`, `/proc/cpuinfo`) üzerinden sistem, bellek, CPU, disk/inode ve süreç verilerini toplar.
* **Üç Çalışma Kipi:** Aynı çekirdek Bash kütüphanesini (`lib/core.sh`) kullanan **CLI**, **TUI (`whiptail`)** ve **GUI (`Zenity`)** arayüzleri.
* **Otomatik Raporlama ve Cron:** Tek komutla veya arayüz üzerinden zamanlanmış görev (`crontab`) ekleme, kaldırma ve durum sorgulama.
* **Eşik Kontrolü ve Loglama:** `config/arac.conf` üzerinden okunan RAM/Disk eşik değerleri aşıldığında uyarı üretme ve tüm işlemleri/hataları tarih damgasıyla `logs/arac.log` dosyasına kaydetme.

---

## Proje Yapısı

```text
pardus-sys-info/
├── src/
│   └── sysprobe.c       # Linux sistem çağrıları ve /proc okuyan C aracı
├── Makefile             # gcc ile derleme ve temizleme kuralları
├── config/
│   └── arac.conf        # Eşik değerleri, izlenecek diskler, log ve cron ayarları
├── lib/
│   └── core.sh          # Tüm kiplerin ortak kullandığı Bash fonksiyonları
├── ui/
│   ├── tui.sh           # whiptail tabanlı terminal arayüzü
│   └── gui.sh           # Zenity tabanlı grafik arayüz
├── arac.sh              # Ana giriş noktası ve argüman yönetimi
└── README.md
```

---

## Bağımlılıklar ve Kurulum (Pardus / Debian)

### 1. Gerekli Paketleri Kurma

```bash
sudo apt update
sudo apt install -y gcc make whiptail zenity cron
```

### 2. Depoyu Klonlama ve Derleme

```bash
git clone [https://github.com/ArdaAnil55/pardus-sys-info.git](https://github.com/ArdaAnil55/pardus-sys-info.git)
cd pardus-sys-info
make
chmod +x arac.sh
```

---

## Kullanım Kılavuzu

| Komut | Açıklama |
| :--- | :--- |
| `./arac.sh --cli` | Sistem, CPU, disk ve en çok RAM kullanan süreçleri terminalde gösterir |
| `./arac.sh --rapor` | Tam sistem raporunu `reports/` altına tarihli dosya olarak kaydeder |
| `./arac.sh --tui` | `whiptail` terminal arayüzünü başlatır |
| `./arac.sh --gui` | `Zenity` grafik arayüzünü başlatır |
| `./arac.sh --cron-ekle` | Otomatik rapor alma görevini `crontab`'a ekler |
| `./arac.sh --cron-durum` | Aktif cron zamanlamasını görüntüler |
| `./arac.sh --cron-kaldir` | Cron görevini kaldırır |
| `./arac.sh --log` | Son 20 log kaydını görüntüler |
| `./arac.sh --help` | Yardım menüsünü gösterir |

### Ekran Görüntüleri

*(Ekran görüntülerini `docs/screenshots/` klasörüne ekleyip aşağıdaki bağlantıları aktif hale getir)*

* **CLI Kipi:** `![CLI Görünümü](docs/screenshots/cli.png)`
* **TUI Kipi (whiptail):** `![TUI Görünümü](docs/screenshots/tui.png)`
* **GUI Kipi (Zenity):** `![GUI Görünümü](docs/screenshots/gui.png)`

---


## Zorunlu Özellikler Tablosu

Aşağıdaki tabloda proje yönergesindeki 10 zorunlu özelliğin kodda hangi dosya ve satırlarda karşılandığı gösterilmiştir:

| No | Özellik | Dosya | Satır | Açıklama |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Üç çalışma kipi (GUI, TUI, CLI) | `arac.sh`, `ui/tui.sh`, `ui/gui.sh` | `arac.sh:39` | `case "$1"` bloğu ile `--cli`, `--tui`, `--gui` kipleri yönlendirilir |
| 2 | Cron ile zamanlama | `lib/core.sh`, `arac.sh` | `lib/core.sh:183`, `arac.sh:60` | `cron_add`, `cron_remove` ve `cron_status` ile `crontab` yönetimi |
| 3 | Günlük (log) tutma | `lib/core.sh` | `lib/core.sh:24` | `log_msg()` fonksiyonu ile tarih damgalı `>>` ve `2>>` log kaydı |
| 4 | Fonksiyonlar (en az 3) | `lib/core.sh` | `lib/core.sh:24, 33, 183` | `load_config`, `log_msg`, `check_dependencies`, `get_sys_summary`, `cron_add` vb. |
| 5 | Koşul ve döngüler (`if`, `case`, `for`/`while`) | `arac.sh`, `lib/core.sh`, `ui/tui.sh` | `arac.sh:39`, `lib/core.sh:37, 99` | `case` argüman yönetimi, `for` bağımlılık/disk döngüsü, `while` menü döngüsü |
| 6 | Bash dizisi | `config/arac.conf`, `lib/core.sh` | `config/arac.conf:8`, `lib/core.sh:34` | `TARGET_DISKS` ve `deps` / `missing` dizileri |
| 7 | Pipe zinciri (3+ komut) | `lib/core.sh` | `lib/core.sh:133-137` | `sysprobe --proc \| grep -E \| sort \| head \| awk` (5 komutlu zincir) |
| 8 | Düzenli ifade (Regex) | `lib/core.sh` | `lib/core.sh:73-80, 112-115, 134, 245-247` | `grep -E '^HOSTNAME='`, `grep -E '^[0-9]+\|'` ve `awk -F'\|'` |
| 9 | Ayarlar (ayar dosyası) | `config/arac.conf`, `lib/core.sh` | `lib/core.sh:15` | `source "$CONFIG_FILE"` ile eşik değerleri, disk listesi ve cron ayarı okunur |
| 10 | Hata kontrolü | `lib/core.sh`, `arac.sh` | `lib/core.sh:33-59`, `arac.sh:31-37` | Eksik bağımlılık, derleme hatası, geçersiz parametre ve çıkış kodu kontrolleri |
