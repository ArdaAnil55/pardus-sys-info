#include <stdio.h>
#include <string.h>

static void print_usage(const char *prog) {
    printf("Kullanim: %s [SECENEK]\n", prog);
    printf("Secenekler:\n");
    printf("  --sys        Sistem ve bellek bilgilerini gosterir\n");
    printf("  --disk PATH  Belirtilen dizinin disk bilgisini gosterir\n");
    printf("  --proc       Surec ozetini listeler\n");
    printf("  --help       Bu yardim mesajini gosterir\n");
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

    fprintf(stderr, "Hata: Bilinmeyen veya henuz eklenmemis secenek: %s\n", argv[1]);
    return 1;
}
