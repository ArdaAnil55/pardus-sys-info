#include <stdio.h>
#include <string.h>
#include <sys/sysinfo.h>
#include <sys/utsname.h>

static void print_usage(const char *prog) {
    printf("Kullanim: %s [SECENEK]\n", prog);
    printf("Secenekler:\n");
    printf("  --sys        Sistem ve bellek bilgilerini gosterir\n");
    printf("  --disk PATH  Belirtilen dizinin disk bilgisini gosterir\n");
    printf("  --proc       Surec ozetini listeler\n");
    printf("  --help       Bu yardim mesajini gosterir\n");
}

static int show_sys_info(void) {
    struct utsname uts;
    struct sysinfo info;

    if (uname(&uts) != 0) {
        perror("uname hatasi");
        return 1;
    }

    if (sysinfo(&info) != 0) {
        perror("sysinfo hatasi");
        return 1;
    }

    unsigned long unit = info.mem_unit ? info.mem_unit : 1;
    unsigned long total_mb = (info.totalram * unit) / (1024UL * 1024UL);
    unsigned long free_mb  = (info.freeram  * unit) / (1024UL * 1024UL);
    unsigned long used_mb  = (total_mb > free_mb) ? (total_mb - free_mb) : 0;
    double usage_pct = (total_mb > 0) ? ((double)used_mb * 100.0 / (double)total_mb) : 0.0;

    printf("HOSTNAME=%s\n", uts.nodename);
    printf("KERNEL=%s\n", uts.release);
    printf("ARCH=%s\n", uts.machine);
    printf("UPTIME_SEC=%ld\n", info.uptime);
    printf("RAM_TOTAL_MB=%lu\n", total_mb);
    printf("RAM_USED_MB=%lu\n", used_mb);
    printf("RAM_FREE_MB=%lu\n", free_mb);
    printf("RAM_USAGE_PCT=%.1f\n", usage_pct);
    printf("LOAD_1M=%.2f\n", info.loads[0] / 65536.0);
    printf("LOAD_5M=%.2f\n", info.loads[1] / 65536.0);
    printf("LOAD_15M=%.2f\n", info.loads[2] / 65536.0);
    printf("PROCS_TOTAL=%u\n", info.procs);

    return 0;
}

int main(int argc, char *argv[]) {
    if (argc < 2) {
        print_usage(argv[0]);
        return 1;
    }

    if (strcmp(argv[1], "--help") == 0) {
        print_usage(argv[0]);
        return 0;
    }

    if (strcmp(argv[1], "--sys") == 0) {
        return show_sys_info();
    }

    fprintf(stderr, "Hata: Bilinmeyen veya henuz eklenmemis secenek: %s\n", argv[1]);
    return 1;
}
