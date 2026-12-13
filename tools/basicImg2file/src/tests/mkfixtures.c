/* mkfixtures DIR - write F-BASIC / N88-BASIC test images and the files in them. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <sys/stat.h>
#ifdef _WIN32
#include <direct.h>
#define mkdir(p, m) _mkdir(p)
#endif

typedef struct {
    char const* name;
    int         fb;
    int         heads, cyls, spt, spc, trk, base;
    int         fat, nfat, dir, dirn;
    int         t0short;
} Fmt;

static Fmt const s_fmts[] = {
    { "f2d",  1, 2, 40, 16,  8,  2, 4,  1, 1, 4, 29, 0 },
    { "f2dd", 1, 2, 80, 16, 16,  2, 4,  1, 1, 4, 29, 0 },
    { "f2hd", 1, 2, 77, 26, 26,  1, 2,  1, 1, 4, 23, 1 },
    { "n1d",  0, 1, 35, 16,  8, 18, 0, 14, 3, 1, 12, 0 },
    { "n2d",  0, 2, 40, 16,  8, 37, 0, 14, 3, 1, 12, 0 },
    { "n2dd", 0, 2, 80, 16, 16, 80, 0, 14, 3, 1, 12, 0 },
    { "n2hd", 0, 2, 77, 26, 26, 70, 0, 24, 3, 1, 22, 1 }
};

static char const*  s_dir;
static uint8_t      s_img[160][27][256];
static uint8_t      s_bad[160][27];
static Fmt const*   s_f;
static int          s_next, s_nfile;

static FILE* out_open(char const* sub, char const* name)
{
    char path[1024];
    FILE* f;
    snprintf(path, sizeof path, "%s/%s", s_dir, sub);
    mkdir(path, 0777);
    snprintf(path, sizeof path, "%s/%s/%s", s_dir, sub, name);
    f = fopen(path, "wb");
    if (!f) { perror(path); exit(1); }
    return f;
}

static void fat_set(int c, int v)
{
    int i;
    for (i = 0; i < s_f->nfat; i++) s_img[s_f->trk][s_f->fat + i][c + (s_f->fb ? 5 : 0)] = (uint8_t)v;
}

static int fat_at(int c) { return s_img[s_f->trk][s_f->fat][c + (s_f->fb ? 5 : 0)]; }

static int clu_new(void)
{
    s_next += s_f->heads == 1 ? 1 : 3;
    while (fat_at(s_next) != 0xFF) s_next++;
    fat_set(s_next, 0xFE);
    return s_next;
}

static void begin(Fmt const* f)
{
    int t, r, i, res;
    s_f = f;
    s_nfile = 0;
    s_next = f->heads == 1 ? 2 : 0;
    memset(s_bad, 0, sizeof s_bad);
    for (t = 0; t < 160; t++)
        for (r = 0; r < 27; r++) memset(s_img[t][r], 0xE5, 256);
    for (r = 1; r <= f->spt; r++) memset(s_img[f->trk][r], f->fb ? 0x00 : 0xFF, 256);
    for (i = 0; i < f->dirn; i++)
        memset(s_img[f->trk + (f->dir - 1 + i) / f->spt][(f->dir - 1 + i) % f->spt + 1], 0xFF, 256);
    for (i = 0; i < f->nfat; i++) memset(s_img[f->trk][f->fat + i], 0xFF, 256);
    if (f->fb) {
        memset(s_img[f->trk][1], 0, 5);
        memset(s_img[0][3], 0, 256);
        memcpy(s_img[0][3], "SYS", 3);
    } else {
        memset(s_img[f->trk][f->fat - 1], ' ', 256);
        memcpy(s_img[f->trk][f->fat - 1], "\x00\x04RUN\"MENU\"", 12);
        res = f->spt / f->spc;
        for (i = 0; i < res; i++) { fat_set(i, 0xFE); fat_set(f->trk * res + i, 0xFE); }
    }
}

static void add(char const* name, int attr, uint8_t const* data, int len, char const* save, int real)
{
    int esz = s_f->fb ? 32 : 16;
    int i = s_f->dir - 1 + s_nfile * esz / 256;
    uint8_t* e = s_img[s_f->trk + i / s_f->spt][i % s_f->spt + 1] + s_nfile * esz % 256;
    int nsec = (len + 255) / 256, c = clu_new(), s = 0;
    FILE* f;
    memset(e, s_f->fb ? 0 : 0xFF, (size_t)esz);
    memcpy(e, name, s_f->fb ? 8 : 9);
    if (s_f->fb) {
        e[11] = (uint8_t)(attr & 3);
        e[12] = attr & 4 ? 0xFF : 0;
        e[13] = attr & 8 ? 0xFF : 0;
        e[14] = (uint8_t)c;
    } else {
        e[9] = (uint8_t)attr;
        e[10] = (uint8_t)c;
    }
    s_nfile++;
    for (;;) {
        int k, n = nsec - s > s_f->spc ? s_f->spc : nsec - s;
        for (k = 0; k < n; k++, s++) {
            int q = c * s_f->spc + k;
            uint8_t* p = s_img[s_f->base + q / s_f->spt][q % s_f->spt + 1];
            int m = len - s * 256 < 256 ? len - s * 256 : 256;
            memset(p, 0, 256);
            memcpy(p, data + s * 256, (size_t)m);
        }
        if (s < nsec) {
            int nx = clu_new();
            fat_set(c, nx);
            c = nx;
        } else {
            fat_set(c, 0xC0 + n - (s_f->fb ? 1 : 0));
            break;
        }
    }
    f = out_open("expected", save);
    fwrite(data, 1, (size_t)real, f);
    fclose(f);
}

static void put16(uint8_t* p, int v)
{
    p[s_f->fb ? 1 : 0] = (uint8_t)v;
    p[s_f->fb ? 0 : 1] = (uint8_t)(v >> 8);
}

static void fill(void)
{
    static uint8_t b[70000];
    char save[64];
    int i, n, p;
    char const* x = s_f->fb ? "f" : "n";
    int text = s_f->fb ? 4 : 0;
    for (i = n = 0; i < 1500; i++) n += sprintf((char*)b + n, "%d PRINT \"LINE %d\"\r\n", i * 10, i);
    b[n] = 0x1A;
    snprintf(save, sizeof save, "%s_text", x);
    add(s_f->fb ? "TEXT    " : "TEXT  ASC", text, b, n + 1, save, n);

    n = s_f->fb ? 3 : 0;
    if (s_f->fb) memset(b, 0xFF, 3);
    for (i = 0, p = 0x1001; i < 300; i++) {
        int len = 20 + i % 40;
        memset(b + n, 'A' + i % 26, (size_t)len);
        put16(b + n, s_f->fb ? (p += len) : len);
        put16(b + n + 2, i * 10 + 10);
        b[n + len - 1] = 0;
        n += len;
    }
    b[n] = b[n + 1] = 0;
    b[n + 2] = 0x1A;
    snprintf(save, sizeof save, "%s_prog", x);
    add(s_f->fb ? "PROG    " : "PROG  BAS", s_f->fb ? 0 : 0x80, b, n + 3, save, n + 2);

    if (s_f->fb) {
        b[0] = 0; put16(b + 1, 5000); put16(b + 3, 0x4000);
        for (i = 0; i < 5000; i++) b[5 + i] = (uint8_t)(i * 7);
        b[5005] = 0xFF; put16(b + 5006, 0); put16(b + 5008, 0x4100); b[5010] = 0x1A;
        n = 5010;
    } else {
        put16(b, 0x8000); put16(b + 2, 0x8000 + 5000);
        for (i = 0; i < 5000; i++) b[4 + i] = (uint8_t)(i * 7);
        b[5004] = 0x1A;
        n = 5004;
    }
    snprintf(save, sizeof save, "%s_mach", x);
    add(s_f->fb ? "MACH    " : "MACH  BIN", s_f->fb ? 2 : 0x11, b, n + 1, save, n);

    for (i = 0; i < 12800; i++) b[i] = (uint8_t)(i * i >> 5);
    snprintf(save, sizeof save, "%s_rand", x);
    add(s_f->fb ? "RAND    " : "RAND  DAT", s_f->fb ? 13 : 0, b, 12800, save, 12800);

    add(s_f->fb ? "A/B:C*  " : "A/B:C*   ", text, (uint8_t const*)"one\r\n\x1a", 6, "name1", 5);
    add(s_f->fb ? "a/b:c*  " : "a/b:c*   ", text, (uint8_t const*)"two\r\n\x1a", 6, "name2", 5);
    add(s_f->fb ? "\xB6\xC5\x8A\xBF\x81   " : "\xB6\xC5\x8A\xBF\x81    ", text, (uint8_t const*)"kana\r\n\x1a", 7, "name3", 6);
}

static void raw_write(char const* ext, int cyls)
{
    char name[64];
    FILE* f;
    int t, r;
    snprintf(name, sizeof name, "%s.%s", s_f->name, ext);
    f = out_open("img", name);
    for (t = 0; t < cyls * s_f->heads; t++)
        for (r = 1; r <= s_f->spt; r++) fwrite(s_img[t][r], 1, !t && s_f->t0short ? 128 : 256, f);
    fclose(f);
}

static void put32(uint8_t* p, uint32_t v)
{
    p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); p[2] = (uint8_t)(v >> 16); p[3] = (uint8_t)(v >> 24);
}

static void d88_write(void)
{
    static uint8_t h[0x2B0];
    uint32_t off = 0x2B0;
    char name[64];
    FILE* f;
    int t, r, n = s_f->cyls * s_f->heads;
    memset(h, 0, sizeof h);
    for (t = 0; t < n; t++) {
        put32(h + 0x20 + t * (s_f->heads == 1 ? 8 : 4), off);
        off += (uint32_t)s_f->spt * (16 + (!t && s_f->t0short ? 128 : 256));
    }
    put32(h + 0x1C, off);
    h[0x1B] = s_f->spt == 26 ? 0x20 : s_f->cyls == 80 ? 0x10 : 0;
    snprintf(name, sizeof name, "%s.d88", s_f->name);
    f = out_open("img", name);
    fwrite(h, 1, sizeof h, f);
    for (t = 0; t < n; t++) {
        for (r = 1; r <= s_f->spt; r++) {
            int rr = (r * 2 - 2) % s_f->spt + 1 + (r > (s_f->spt + 1) / 2);
            int len = !t && s_f->t0short ? 128 : 256;
            uint8_t s[16] = { 0 };
            s[0] = (uint8_t)(t / s_f->heads); s[1] = (uint8_t)(t % s_f->heads); s[2] = (uint8_t)rr; s[3] = len == 256;
            s[4] = (uint8_t)s_f->spt;
            s[8] = s_bad[t][rr] ? 0xB0 : 0;
            s[14] = (uint8_t)len; s[15] = (uint8_t)(len >> 8);
            fwrite(s, 1, 16, f);
            fwrite(s_img[t][rr], 1, (size_t)len, f);
        }
    }
    fclose(f);
}

static void imh_write(void)
{
    char name[64];
    FILE* f;
    int t, r;
    snprintf(name, sizeof name, "%s.imh", s_f->name);
    f = out_open("img", name);
    for (t = 0; t < s_f->cyls * s_f->heads; t++) {
        for (r = 1; r <= s_f->spt; r++) fputc(s_bad[t][r] ? 'x' : '.', f);
        fputc('\n', f);
    }
    fclose(f);
}

int main(int argc, char* argv[])
{
    size_t i;
    if (argc < 2) return 1;
    s_dir = argv[1];
    mkdir(s_dir, 0777);
    for (i = 0; i < sizeof s_fmts / sizeof s_fmts[0]; i++) {
        Fmt f = s_fmts[i];
        char name[16];
        begin(&f);
        fill();
        raw_write("img", f.cyls);
        d88_write();
        snprintf(name, sizeof name, "%sbad", s_fmts[i].name);
        f.name = name;
        s_bad[f.base + 3 * f.spc / f.spt][3 * f.spc % f.spt + 2] = 1;
        raw_write("img", f.cyls);
        imh_write();
        d88_write();
        snprintf(name, sizeof name, "%schn", s_fmts[i].name);
        fat_set(3, 3);
        raw_write("img", f.cyls);
        begin(&f);
        snprintf(name, sizeof name, "%snew", s_fmts[i].name);
        raw_write("img", f.cyls);
    }
    return 0;
}
