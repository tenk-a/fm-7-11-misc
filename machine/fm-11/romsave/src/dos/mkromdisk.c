/* mkromdisk - FM-11 EX/BS ROM saver disk: build / d77 / extract */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#ifdef _WIN32
#include <direct.h>
#define MKDIR(d) _mkdir(d)
#else
#include <sys/stat.h>
#define MKDIR(d) mkdir(d, 0777)
#endif

#define SEC 256
#define BOOT_TRACK (26 * 128)
#define TOTAL (153 * 26)
#define SPC 4
#define RESERVED 1
#define NFATS 2
#define SPF 6
#define ROOTENT 64
#define ROOTSEC (ROOTENT * 32 / SEC)
#define DATA0 (RESERVED + NFATS * SPF + ROOTSEC)
#define IMGSIZE (BOOT_TRACK + TOTAL * SEC)
#define DATE (((2026 - 1980) << 9) | (10 << 5) | 22)
#define SUB_LBA DATA0
#define BOOT_LBA (DATA0 + 80)
#define NTRK 154
#define D77HDR 0x2B0

static char const* const s_name[2] = { "SUBSYS11", "BIOS86  " };
static int const s_size[2] = { 20480, 4096 };

static void w16(uint8_t *p, unsigned v) { p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); }
static void w32(uint8_t *p, uint32_t v) { w16(p, (unsigned)(v & 0xFFFF)); w16(p + 2, (unsigned)(v >> 16)); }
static unsigned r16(uint8_t const* p) { return p[0] | (p[1] << 8); }
static uint32_t r32(uint8_t const* p) { return r16(p) | ((uint32_t)r16(p + 2) << 16); }

static int lba(int cluster) { return DATA0 + (cluster - 2) * SPC; }

static void die(char const* msg, char const* arg)
{
    fprintf(stderr, "error: %s%s%s\n", msg, arg ? " " : "", arg ? arg : "");
    exit(1);
}

static uint8_t* load(char const* path, long *len)
{
    FILE *fp = fopen(path, "rb");
    uint8_t *buf;
    long n;
    if (!fp) die("cannot open", path);
    fseek(fp, 0, SEEK_END);
    n = ftell(fp);
    fseek(fp, 0, SEEK_SET);
    buf = (uint8_t*)malloc((size_t)n + 1);
    if (!buf || fread(buf, 1, (size_t)n, fp) != (size_t)n) die("cannot read", path);
    fclose(fp);
    *len = n;
    return buf;
}

static void save(char const* path, uint8_t const* p, long n)
{
    FILE *fp = fopen(path, "wb");
    if (!fp || fwrite(p, 1, (size_t)n, fp) != (size_t)n) die("cannot write", path);
    fclose(fp);
}

static void fat_put(uint8_t *fat, int c, unsigned v)
{
    int o = c * 3 / 2;
    if (c & 1) {
        fat[o] = (uint8_t)((fat[o] & 0x0F) | ((v & 0x0F) << 4));
        fat[o + 1] = (uint8_t)(v >> 4);
    } else {
        fat[o] = (uint8_t)(v & 0xFF);
        fat[o + 1] = (uint8_t)((fat[o + 1] & 0xF0) | (v >> 8));
    }
}

static void volume(uint8_t *vol)
{
    uint8_t *bs = vol, *root, fat[SPF * SEC];
    int i, k, clu = 2, n, first[2], o;
    char const* msg = "ROM saver disk. Boot it on an FM-11 EX/BS.";

    memset(vol, 0, TOTAL * SEC);
    memset(fat, 0, sizeof fat);
    bs[0] = 0xEB; bs[1] = 0x3C; bs[2] = 0x90;
    memcpy(bs + 3, "FM11ROM ", 8);
    w16(bs + 11, SEC); bs[13] = SPC; w16(bs + 14, RESERVED); bs[16] = NFATS;
    w16(bs + 17, ROOTENT); w16(bs + 19, TOTAL); bs[21] = 0xF0; w16(bs + 22, SPF);
    w16(bs + 24, 26); w16(bs + 26, 2);
    bs[38] = 0x29;
    w32(bs + 39, 0x20261022UL);
    memcpy(bs + 43, "ROMSAVER   ", 11);
    memcpy(bs + 54, "FAT12   ", 8);
    memcpy(bs + 64, msg, strlen(msg));
    fat_put(fat, 0, 0xFF0);
    fat_put(fat, 1, 0xFFF);
    for (i = 0; i < 2; ++i) {
        n = (s_size[i] + SPC * SEC - 1) / (SPC * SEC);
        first[i] = clu;
        for (k = 0; k < n; ++k) {
            fat_put(fat, clu, k == n - 1 ? 0xFFF : (unsigned)(clu + 1));
            ++clu;
        }
    }
    for (i = 0; i < NFATS; ++i)
        memcpy(vol + (RESERVED + i * SPF) * SEC, fat, sizeof fat);
    root = vol + (RESERVED + NFATS * SPF) * SEC;
    memcpy(root, "ROMSAVER   ", 11);
    root[11] = 0x08;
    w16(root + 24, DATE);
    for (i = 0; i < 2; ++i) {
        o = 32 * (i + 1);
        memcpy(root + o, s_name[i], 8);
        memcpy(root + o + 8, "ROM", 3);
        root[o + 11] = 0x20;
        w16(root + o + 24, DATE);
        w16(root + o + 26, (unsigned)first[i]);
        w32(root + o + 28, (uint32_t)s_size[i]);
    }
    if (lba(first[0]) != SUB_LBA || lba(first[1]) != BOOT_LBA) die("layout mismatch", 0);
}

static void cmd_build(char const* out, char const* binfile)
{
    long plen;
    uint8_t *prog = load(binfile, &plen), *img;
    if (plen > BOOT_TRACK) die("program too large for the boot track", binfile);
    img = (uint8_t*)calloc(1, IMGSIZE);
    memcpy(img, prog, (size_t)plen);
    volume(img + BOOT_TRACK);
    save(out, img, IMGSIZE);
    printf("%s: %d bytes, program %ld bytes, SUBSYS11.ROM at sector %d, BIOS86.ROM at sector %d\n",
           out, IMGSIZE, plen, SUB_LBA, BOOT_LBA);
}

static void cmd_d77(char const* in, char const* out)
{
    long len;
    uint8_t *raw = load(in, &len), *d, *p;
    int g, r, trk = 26 * (16 + SEC), size0 = 26 * (16 + 128);
    long total = D77HDR + size0 + (long)(NTRK - 1) * trk;
    if (len != IMGSIZE) die("bad size of", in);
    d = (uint8_t*)calloc(1, (size_t)total);
    memcpy(d, "FM-11 FDD", 9);
    d[0x1B] = 0x20;
    w32(d + 0x1C, (uint32_t)total);
    p = d + D77HDR;
    for (g = 0; g < NTRK; ++g) {
        w32(d + 0x20 + 4 * g, (uint32_t)(p - d));
        for (r = 0; r < 26; ++r) {
            int ss = g == 0 ? 128 : SEC;
            uint8_t const* src = g == 0 ? raw + r * 128 : raw + BOOT_TRACK + (g - 1) * 26 * SEC + r * SEC;
            p[0] = (uint8_t)(g / 2); p[1] = (uint8_t)(g % 2); p[2] = (uint8_t)(r + 1);
            p[3] = (uint8_t)(g == 0 ? 0 : 1);
            w16(p + 4, 26);
            p[6] = (uint8_t)(g == 0 ? 0x40 : 0);
            w16(p + 14, (unsigned)ss);
            memcpy(p + 16, src, (size_t)ss);
            p += 16 + ss;
        }
    }
    save(out, d, total);
    printf("%s: D77 image of %s\n", out, in);
}

static uint8_t* from_d77(uint8_t const* d, long len)
{
    uint8_t *raw = (uint8_t*)calloc(1, IMGSIZE);
    int g, i, r;
    for (g = 0; g < NTRK; ++g) {
        uint32_t o = r32(d + 0x20 + 4 * g);
        unsigned n;
        uint8_t const* sp[27];
        unsigned sl[27];
        if ((long)o + 16 > len) die("broken d77", 0);
        n = r16(d + o + 4);
        memset(sp, 0, sizeof sp);
        for (i = 0; i < (int)n; ++i) {
            unsigned size = r16(d + o + 14);
            r = d[o + 2];
            if (r >= 1 && r <= 26) { sp[r] = d + o + 16; sl[r] = size; }
            o += 16 + size;
        }
        for (r = 1; r <= 26; ++r) {
            long dst = g == 0 ? (long)(r - 1) * 128 : BOOT_TRACK + (long)(g - 1) * 26 * SEC + (long)(r - 1) * SEC;
            if (sp[r] && dst + sl[r] <= IMGSIZE) memcpy(raw + dst, sp[r], sl[r]);
        }
    }
    return raw;
}

static int ext_is(char const* p, char const* ext)
{
    return p[0] == '.' && (p[1] | 0x20) == ext[0] && p[2] == ext[1] && p[3] == ext[2];
}

static void cmd_extract(char const* image, char const* outdir)
{
    long len;
    uint8_t *img = load(image, &len), *vol, *root, *fat;
    int i;
    size_t l = strlen(image);
    if (l > 4 && (ext_is(image + l - 4, "d77") || ext_is(image + l - 4, "d88")))
        img = from_d77(img, len), len = IMGSIZE;
    if (len != IMGSIZE) die("unexpected size of", image);
    vol = img + BOOT_TRACK;
    MKDIR(outdir);
    root = vol + (RESERVED + NFATS * SPF) * SEC;
    fat = vol + RESERVED * SEC;
    for (i = 0; i < ROOTENT; ++i) {
        uint8_t const* e = root + i * 32;
        char name[16], path[1024];
        int c, k, m = 0;
        uint32_t size, got = 0;
        uint8_t *data;
        if (e[0] == 0 || e[0] == 0xE5 || (e[11] & 8)) continue;
        for (k = 0; k < 8 && e[k] != ' '; ++k) name[m++] = (char)e[k];
        name[m++] = '.';
        for (k = 8; k < 11 && e[k] != ' '; ++k) name[m++] = (char)e[k];
        name[m] = 0;
        c = (int)r16(e + 26);
        size = r32(e + 28);
        data = (uint8_t*)calloc(1, (size_t)size + SPC * SEC);
        while (c >= 2 && c < 0xFF8 && got < size) {
            unsigned v;
            int o = c * 3 / 2;
            memcpy(data + got, vol + lba(c) * SEC, SPC * SEC);
            got += SPC * SEC;
            v = fat[o] | (fat[o + 1] << 8);
            c = (c & 1) ? (int)(v >> 4) : (int)(v & 0xFFF);
        }
        sprintf(path, "%s/%s", outdir, name);
        save(path, data, (long)size);
        printf("%s: %lu bytes\n", name, (unsigned long)size);
        free(data);
    }
}

int main(int argc, char **argv)
{
    if (argc == 4 && !strcmp(argv[1], "build")) cmd_build(argv[2], argv[3]);
    else if (argc == 4 && !strcmp(argv[1], "d77")) cmd_d77(argv[2], argv[3]);
    else if (argc == 4 && !strcmp(argv[1], "extract")) cmd_extract(argv[2], argv[3]);
    else {
        fputs("usage: mkromdisk build OUT.2hd PROG.bin | d77 IN.2hd OUT.d77 | extract IMAGE DIR\n", stderr);
        return 1;
    }
    return 0;
}
