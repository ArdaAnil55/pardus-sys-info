#include <ctype.h>
#include <dirent.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/statvfs.h>
#include <sys/sysinfo.h>
#include <sys/utsname.h>

static void print_usage(const char *prog) {
    printf("Kullanim: %s [SECENEK]\n", prog);
    printf("Secenekler:\n");
    printf("  --sys          Sistem ve bellek bilgilerini gosterir\n");
    printf("  --disk [PATH]  Belirtilen dizinin disk bilgisini gosterir (varsayilan: /)\n");
    printf("  --proc         Surec ozetini (PID|STATE|RSS_KB|NAME) listeler\n");
    printf("  --cpu          Islemci modeli ve cekirdek sayisini gosterir\n");
    printf("  --help         Bu yardim mesajini gosterir\n");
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

static int show_disk_info(const char *path) {
    struct statvfs st;

    if (statvfs(path, &st) != 0) {
        perror("statvfs hatasi");
        return 1;
    }

    unsigned long long total_bytes = (unsigned long long)st.f_blocks * st.f_frsize;
    unsigned long long free_bytes  = (unsigned long long)st.f_bavail * st.f_frsize;
    unsigned long long used_bytes  = (total_bytes > free_bytes) ? (total_bytes - free_bytes) : 0;

    double gb = 1024.0 * 1024.0 * 1024.0;
    double total_gb  = (double)total_bytes / gb;
    double used_gb   = (double)used_bytes / gb;
    double free_gb   = (double)free_bytes / gb;
    double usage_pct = (total_bytes > 0) ? ((double)used_bytes * 100.0 / (double)total_bytes) : 0.0;

    printf("DISK_PATH=%s\n", path);
    printf("DISK_TOTAL_GB=%.2f\n", total_gb);
    printf("DISK_USED_GB=%.2f\n", used_gb);
    printf("DISK_FREE_GB=%.2f\n", free_gb);
    printf("DISK_USAGE_PCT=%.1f\n", usage_pct);
    printf("INODES_TOTAL=%lu\n", (unsigned long)st.f_files);
    printf("INODES_FREE=%lu\n", (unsigned long)st.f_favail);

    return 0;
}

static int is_numeric(const char *str) {
    if (!str || *str == '\0') {
        return 0;
    }
    for (const char *p = str; *p != '\0'; p++) {
        if (!isdigit((unsigned char)*p)) {
            return 0;
        }
    }
    return 1;
}

static int show_proc_info(void) {
    DIR *dir = opendir("/proc");
    if (!dir) {
        perror("/proc acilamadi");
        return 1;
    }

    printf("PID|STATE|RSS_KB|NAME\n");

    struct dirent *entry;
    while ((entry = readdir(dir)) != NULL) {
        if (!is_numeric(entry->d_name)) {
            continue;
        }

        char path[512];
        snprintf(path, sizeof(path), "/proc/%s/status", entry->d_name);

        FILE *fp = fopen(path, "r");
        if (!fp) {
            continue;
        }

        char line[256];
        char name[128] = "unknown";
        char state = '?';
        unsigned long rss_kb = 0;

        while (fgets(line, sizeof(line), fp)) {
            if (strncmp(line, "Name:", 5) == 0) {
                sscanf(line + 5, " %127s", name);
            } else if (strncmp(line, "State:", 6) == 0) {
                sscanf(line + 6, " %c", &state);
            } else if (strncmp(line, "VmRSS:", 6) == 0) {
                sscanf(line + 6, " %lu", &rss_kb);
            }
        }

        fclose(fp);
        printf("%s|%c|%lu|%s\n", entry->d_name, state, rss_kb, name);
    }

    closedir(dir);
    return 0;
}

static int show_cpu_info(void) {
    FILE *fp = fopen("/proc/cpuinfo", "r");
    if (!fp) {
        perror("/proc/cpuinfo acilamadi");
        return 1;
    }

    char line[256];
    char model[128] = "Bilinmiyor";
    double mhz = 0.0;
    int cores = 0;
    int model_found = 0;

    while (fgets(line, sizeof(line), fp)) {
        if (strncmp(line, "processor", 9) == 0) {
            cores++;
        } else if (!model_found && strncmp(line, "model name", 10) == 0) {
            char *colon = strchr(line, ':');
            if (colon) {
                colon++;
                while (*colon == ' ' || *colon == '\t') {
                    colon++;
                }
                strncpy(model, colon, sizeof(model) - 1);
                model[sizeof(model) - 1] = '\0';
                model[strcspn(model, "\r\n")] = '\0';
                model_found = 1;
            }
        } else if (mhz == 0.0 && strncmp(line, "cpu MHz", 7) == 0) {
            char *colon = strchr(line, ':');
            if (colon) {
                sscanf(colon + 1, " %lf", &mhz);
            }
        }
    }

    fclose(fp);

    printf("CPU_MODEL=%s\n", model);
    printf("CPU_CORES=%d\n", cores);
    printf("CPU_MHZ=%.1f\n", mhz);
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

    if (strcmp(argv[1], "--disk") == 0) {
        const char *path = (argc >= 3) ? argv[2] : "/";
        return show_disk_info(path);
    }

    if (strcmp(argv[1], "--proc") == 0) {
        return show_proc_info();
    }

    if (strcmp(argv[1], "--cpu") == 0) {
	return show_cpu_info();
    }

    fprintf(stderr, "Hata: Bilinmeyen secenek: %s\n", argv[1]);
    return 1;
}
