/* msdosImg2file - extract files from MS-DOS FAT disk images, detect damage. */
#define _FILE_OFFSET_BITS 64
#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <stdint.h>
#include <stdarg.h>
#include <time.h>
#include <errno.h>
#include <sys/types.h>
#include <sys/stat.h>
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <direct.h>
#include <sys/utime.h>
#define MKDIR(p)        _mkdir(p)
#define UTIMBUF         struct _utimbuf
#define UTIME(p, t)     _utime(p, t)
#define SEEK64(f, o)    _fseeki64(f, (long long)(o), SEEK_SET)
#define DIRSEP          '\\'
#else
#include <utime.h>
#define MKDIR(p)        mkdir(p, 0777)
#define UTIMBUF         struct utimbuf
#define UTIME(p, t)     utime(p, t)
#define SEEK64(f, o)    fseeko(f, (off_t)(o), SEEK_SET)
#define DIRSEP          '/'
#endif

#define VERSION "0.43"
#define PROG_NAME "msdosImg2file"

static int strncasecmp_x(const char *a, const char *b, size_t n);
#include "zipmem.h"
#include "sjisname.h"

typedef struct {
    uint8_t c, h, r, n, status, deleted;
    uint32_t size;
    int64_t off;
} D88Sec;

static FILE    *g_fp;
static int64_t  g_fsize;
static int64_t  g_base;
static int      g_d88;
static uint32_t d88_toff[164];
static uint32_t d88_cum[165];
static int      d88_ntrk;
static D88Sec   d88_sec[256];
static int      d88_nsec, d88_cur = -1;

static uint8_t *imh_bad;
static uint32_t imh_n, imh_nbad;
static uint32_t imh_ssz;
static char     imh_name[1024];

static uint8_t *g_mem;
static int64_t  g_fm11off;
static int64_t  g_fm11t1;

#define D88_SPLIT (4096 / 128)

#define FMT_AUTO  0
#define FMT_RAW   1
#define FMT_D88   2
#define FMT_DIM   3
#define FMT_SASI  4
#define FMT_SCSI  5
#define SYS_AUTO  0
#define SYS_DOS   1
#define SYS_HUMAN 2

static int      o_fmt, o_sys, o_fatbits, o_fatbe = -1;
static int      g_h68;
static int      g_fatbe;
static const char *g_h68fmt;
static int      g_dim = -1, g_dim_bps, g_dim_spt, g_dim_ntrk, g_dim_nsaved;

typedef struct { char name[9]; int flag; uint32_t start, size; } HPart;
static HPart    hparts[15];
static int      nhparts, hpart_sel = -1, h68_rec, h68_unit;
static int64_t  h68_tbl = -1;

static uint32_t be16(const uint8_t *p) { return (uint32_t)p[0] << 8 | p[1]; }
static uint32_t be32(const uint8_t *p) { return (uint32_t)p[0] << 24 | (uint32_t)p[1] << 16 | (uint32_t)p[2] << 8 | p[3]; }

static int rd_at(int64_t off, void *buf, size_t n)
{
    if (off < 0 || off + (int64_t)n > g_fsize) return 0;
    if (g_mem) { memcpy(buf, g_mem + off, n); return 1; }
    if (SEEK64(g_fp, off) != 0) return 0;
    return fread(buf, 1, n, g_fp) == n;
}

static int dim_mem(void)
{
    static const struct { int type, bps, spt, ntrk; } dt[] = {
        { 0, 1024, 8, 154 }, { 1, 1024, 9, 160 }, { 2, 512, 15, 160 }, { 3, 1024, 9, 160 }, { 9, 512, 18, 160 },
    };
    uint8_t h[256], *m;
    int i, k, last = 0, nsaved = 0, ntrk, omit;
    int64_t bpt, src = 256;
    if (g_fsize < 256 || !rd_at(0, h, 256) || memcmp(h + 0xAB, "DIFC HEADER", 11) != 0) return 0;
    for (k = 0; k < (int)(sizeof dt / sizeof dt[0]); k++)
        if (dt[k].type == h[0]) break;
    if (k == (int)(sizeof dt / sizeof dt[0])) die("DIM: unknown type %02X", h[0]);
    bpt = (int64_t)dt[k].bps * dt[k].spt;
    for (i = 0; i < 170; i++)
        if (h[1 + i]) { nsaved++; last = i + 1; }
    ntrk = last > dt[k].ntrk ? last : dt[k].ntrk;
    omit = g_fsize < 256 + ntrk * bpt;
    if (omit && g_fsize < 256 + nsaved * bpt) die("DIM: the image is short (%lld bytes, %d tracks of %lld bytes)", (long long)g_fsize, nsaved, (long long)bpt);
    m = (uint8_t *)malloc((size_t)(ntrk * bpt));
    if (!m) die("out of memory");
    for (i = 0; i < ntrk; i++) {
        uint8_t *d = m + i * bpt;
        if (!omit) {
            if (!rd_at(256 + i * bpt, d, (size_t)bpt)) memset(d, 0xE5, (size_t)bpt);
        } else if (i < 170 && h[1 + i]) {
            if (!rd_at(src, d, (size_t)bpt)) memset(d, 0xE5, (size_t)bpt);
            src += bpt;
        } else {
            memset(d, 0xE5, (size_t)bpt);
        }
    }
    g_mem = m;
    g_fsize = ntrk * bpt;
    g_dim = h[0];
    g_dim_bps = dt[k].bps;
    g_dim_spt = dt[k].spt;
    g_dim_ntrk = ntrk;
    g_dim_nsaved = nsaved;
    return 1;
}

static int fm11_track(int64_t size)
{
    switch (size) {
    case 3328 + 153 * 6656L:
        return 6656;
    case 3328 + 153 * 7680L:
        return 7680;
    case 3328 + 153 * 8192L:
        return 8192;
    default:
        break;
    }
    return 0;
}

static int d88_probe(void)
{
    uint8_t h[0x2B0];
    int i;
    uint32_t first = 0;
    if (g_fsize < 0x2B0 || !rd_at(0, h, sizeof h)) return 0;
    if (le32(h + 0x1C) != (uint32_t)g_fsize) return 0;
    for (i = 0; i < 164; i++) {
        d88_toff[i] = le32(h + 0x20 + i * 4);
        if (d88_toff[i] && !first) first = d88_toff[i];
        if (d88_toff[i] && (d88_toff[i] >= (uint32_t)g_fsize || d88_toff[i] < 0x20)) return 0;
    }
    if (first < 0x2A0 || first > 0x2B0) return 0;
    d88_ntrk = (int)((first - 0x20) / 4);
    if (d88_ntrk > 164) d88_ntrk = 164;
    return 1;
}

static void d88_load(int t)
{
    uint8_t h[16];
    int64_t pos;
    int i, n;
    if (t == d88_cur) return;
    d88_cur = t;
    d88_nsec = 0;
    if (t < 0 || t >= d88_ntrk || !d88_toff[t]) return;
    pos = d88_toff[t];
    if (!rd_at(pos, h, 16)) return;
    n = (int)le16(h + 4);
    if (n > 256) n = 256;
    for (i = 0; i < n; i++) {
        D88Sec *s = &d88_sec[i];
        if (!rd_at(pos, h, 16)) break;
        s->c = h[0]; s->h = h[1]; s->r = h[2]; s->n = h[3];
        s->deleted = h[7]; s->status = h[8];
        s->size = le16(h + 14);
        s->off = pos + 16;
        pos += 16 + s->size;
        d88_nsec++;
    }
}

static void d88_count(void)
{
    uint8_t h[16];
    int t;
    uint32_t sum = 0;
    for (t = 0; t < d88_ntrk; t++) {
        d88_cum[t] = sum;
        if (d88_toff[t] && rd_at(d88_toff[t], h, 16)) sum += le16(h + 4);
    }
    d88_cum[d88_ntrk] = sum;
}

static int fm11_d88_mem(void)
{
    uint8_t *m, *bad;
    int64_t len = 0, o = 0;
    int t, i, j, s1;
    d88_load(0);
    if (d88_nsec != 26) return 0;
    for (i = 0; i < 26; i++)
        if (d88_sec[i].size != 128) return 0;
    d88_load(1);
    if (d88_nsec < 1) return 0;
    s1 = (int)d88_sec[0].size;
    if (s1 != 256 && s1 != 512 && s1 != 1024) return 0;
    for (t = 0; t < d88_ntrk; t++) {
        d88_load(t);
        for (i = 0; i < d88_nsec; i++) len += d88_sec[i].size;
        if (t == 1) g_fm11t1 = len - 3328;
    }
    m = (uint8_t *)malloc((size_t)len);
    bad = (uint8_t *)calloc((size_t)(len / 128 + 1), 1);
    if (!m || !bad) die("out of memory");
    imh_nbad = 0;
    for (t = 0; t < d88_ntrk; t++) {
        d88_load(t);
        for (j = 1; j <= 255; j++)
            for (i = 0; i < d88_nsec; i++) {
                D88Sec *s = &d88_sec[i];
                int64_t k;
                if (s->r != j) continue;
                if (!rd_at(s->off, m + o, s->size)) memset(m + o, 0, s->size);
                if (s->status) {
                    for (k = o / 128; k < (o + s->size) / 128; k++) bad[k] = 1;
                    imh_nbad++;
                }
                o += s->size;
            }
    }
    g_mem = m;
    g_fsize = o;
    imh_bad = bad;
    imh_n = (uint32_t)(o / 128);
    imh_ssz = 128;
    snprintf(imh_name, sizeof imh_name, "(the D77 sector status)");
    d88_cur = -1;
    return 1;
}

static const char *base_name(const char *p)
{
    const char *a = strrchr(p, '/'), *b = strrchr(p, '\\');
    if (b > a) a = b;
    return a ? a + 1 : p;
}

static int ext_eq(const char *name, const char *ext)
{
    const char *dot = strrchr(name, '.');
    return dot && strncasecmp_x(dot + 1, ext, strlen(ext) + 1) == 0;
}

static void imh_parse(const uint8_t *text, size_t len, const char *name)
{
    size_t i;
    uint32_t cap = 4096;
    imh_bad = (uint8_t *)malloc(cap);
    imh_n = imh_nbad = 0;
    for (i = 0; i < len; i++) {
        int c = text[i];
        if (c != '.' && c != 'x' && c != 'X') continue;
        if (imh_n == cap) { cap *= 2; imh_bad = (uint8_t *)realloc(imh_bad, cap); }
        imh_bad[imh_n++] = (uint8_t)(c != '.');
        imh_nbad += (c != '.');
    }
    snprintf(imh_name, sizeof imh_name, "%s", name);
}

static void imh_read(const char *fname)
{
    size_t len;
    uint8_t *t = slurp(fname, &len);
    if (!t) die("can't open the error sector information: %s", fname);
    imh_parse(t, len, fname);
    free(t);
}

static int imh_exists(const char *img, char *out, size_t outsz)
{
    static const char *ext[] = { ".imh", ".IMH", ".Imh" };
    char tmp[1024];
    const char *dot = strrchr(img, '.');
    const char *sep = strrchr(img, '/');
    const char *sep2 = strrchr(img, '\\');
    size_t len = strlen(img), i;
    FILE *f;
    if (sep2 > sep) sep = sep2;
    if (dot && (!sep || dot > sep)) len = (size_t)(dot - img);
    for (i = 0; i < 3; i++) {
        if (len + 5 > sizeof tmp) return 0;
        memcpy(tmp, img, len);
        strcpy(tmp + len, ext[i]);
        f = fopen(tmp, "rb");
        if (f) { fclose(f); snprintf(out, outsz, "%s", tmp); return 1; }
    }
    return 0;
}

typedef struct {
    int      have;
    char     name[1024];
    int      sector_bytes, spt, heads, cyls;
    int64_t  offset;
    char     imh[1024];
    uint32_t imh_ssz;
} Imi;
static Imi g_imi = { 0, "", 0, 0, 0, 0, -1, "", 0 };

static char *trim(char *s)
{
    char *e;
    while (*s == ' ' || *s == '\t') s++;
    e = s + strlen(s);
    while (e > s && (e[-1] == ' ' || e[-1] == '\t' || e[-1] == '\r' || e[-1] == '\n')) *--e = 0;
    return s;
}

static int imi_exists(const char *img, char *out, size_t outsz)
{
    char tmp[1024];
    const char *dot = strrchr(img, '.');
    const char *sep = strrchr(img, '/');
    const char *sep2 = strrchr(img, '\\');
    size_t len = strlen(img), i;
    static const char *ext[] = { ".imi", ".IMI", ".Imi" };
    FILE *f;
    if (sep2 > sep) sep = sep2;
    if (dot && (!sep || dot > sep)) len = (size_t)(dot - img);
    for (i = 0; i < 3; i++) {
        if (len + 5 > sizeof tmp) return 0;
        memcpy(tmp, img, len);
        strcpy(tmp + len, ext[i]);
        f = fopen(tmp, "rb");
        if (f) { fclose(f); snprintf(out, outsz, "%s", tmp); return 1; }
    }
    return 0;
}

static char *g_imi_text;

static void imi_parse(const uint8_t *text, size_t len, const char *fname)
{
    char line[1024], sect[64] = "";
    size_t pos = 0;
    snprintf(g_imi.name, sizeof g_imi.name, "%s", fname);
    g_imi.have = 1;
    g_imi_text = (char *)malloc(len + 1);
    memcpy(g_imi_text, text, len);
    g_imi_text[len] = 0;
    while (pos < len) {
        size_t n = 0;
        char *p, *eq, *k, *v, *c;
        while (pos < len && text[pos] != '\n' && n < sizeof line - 1) line[n++] = (char)text[pos++];
        if (pos < len && text[pos] == '\n') pos++;
        line[n] = 0;
        p = trim(line);
        if (!*p || *p == ';' || *p == '#') continue;
        if (*p == '[') {
            char *e = strchr(p, ']');
            if (e) { *e = 0; snprintf(sect, sizeof sect, "%s", p + 1); }
            for (c = sect; *c; c++) *c = (char)tolower((unsigned char)*c);
            continue;
        }
        eq = strchr(p, '=');
        if (!eq) continue;
        *eq = 0;
        k = trim(p);
        v = eq + 1;
        c = strstr(v, " ;");
        if (c) *c = 0;
        v = trim(v);
        for (c = k; *c; c++) *c = (char)tolower((unsigned char)*c);
        if (!strcmp(sect, "geometry")) {
            if (!strcmp(k, "sector_bytes")) g_imi.sector_bytes = (int)strtol(v, 0, 0);
            else if (!strcmp(k, "sectors_per_track")) g_imi.spt = (int)strtol(v, 0, 0);
            else if (!strcmp(k, "heads")) g_imi.heads = (int)strtol(v, 0, 0);
            else if (!strcmp(k, "cylinders")) g_imi.cyls = (int)strtol(v, 0, 0);
        } else if (!strcmp(sect, "volume")) {
            if (!strcmp(k, "offset")) g_imi.offset = strtoll(v, 0, 0);
        } else if (!strcmp(sect, "imh")) {
            if (!strcmp(k, "file")) snprintf(g_imi.imh, sizeof g_imi.imh, "%s", v);
            else if (!strcmp(k, "sector_bytes")) g_imi.imh_ssz = (uint32_t)strtol(v, 0, 0);
        }
    }
}

static void imi_read(const char *fname)
{
    size_t len;
    uint8_t *t = slurp(fname, &len);
    if (!t) die("can't open the image information file: %s", fname);
    imi_parse(t, len, fname);
    free(t);
}

static void imi_relative(const char *rel, char *out, size_t sz)
{
    const char *sep = strrchr(g_imi.name, '/'), *sep2 = strrchr(g_imi.name, '\\');
    size_t n;
    if (sep2 > sep) sep = sep2;
    if (rel[0] == '/' || rel[0] == '\\' || (isalpha((unsigned char)rel[0]) && rel[1] == ':') || !sep) {
        snprintf(out, sz, "%s", rel);
        return;
    }
    n = (size_t)(sep - g_imi.name) + 1;
    if (n >= sz) n = sz - 1;
    memcpy(out, g_imi.name, n);
    snprintf(out + n, sz - n, "%s", rel);
}

static char zip_img_name[300];
static void zip_prepare(const char *path, int have_imi_option)
{
    int i, iimg = -1, iimh = -1, iimi = -1;
    size_t len;
    uint8_t *t;
    if (!zip_open(path)) die("%s: empty zip", path);
    for (i = 0; i < z_n; i++) {
        const char *b = base_name(z_ent[i].name);
        size_t nl = strlen(z_ent[i].name);
        if (nl && z_ent[i].name[nl - 1] == '/') continue;
        if (ext_eq(b, "imi")) { if (iimi < 0) iimi = i; }
        else if (ext_eq(b, "imh")) { if (iimh < 0) iimh = i; }
        else if (iimg < 0) iimg = i;
    }
    if (iimg < 0) die("%s: no image in the zip", path);
    if (iimi >= 0 && !have_imi_option) {
        t = zip_get(&z_ent[iimi], &len);
        imi_parse(t, len, z_ent[iimi].name);
        free(t);
    }
    if (g_imi.have && g_imi.imh[0])
        for (i = 0; i < z_n; i++)
            if (!strncasecmp_x(base_name(z_ent[i].name), base_name(g_imi.imh), 1024)) iimh = i;
    if (iimh >= 0) z_imh = zip_get(&z_ent[iimh], &z_imh_len);
    g_mem = zip_get(&z_ent[iimg], &len);
    g_fsize = (int64_t)len;
    snprintf(zip_img_name, sizeof zip_img_name, "%s", base_name(z_ent[iimg].name));
}

static int      bps, spc, res, nfats, rootent, media, spt, heads, fat_bits;
static uint32_t tot, spf, fat_lba, root_lba, data_lba, nclu, root_clu;
static uint8_t *fat;
static uint8_t *fat_bad;
static uint32_t fat_diff;

static int64_t lba_off(uint32_t lba)
{
    if (g_fm11off)
        return lba ? g_fm11off + (int64_t)(lba - 1) * bps : g_base;
    return g_base + (int64_t)lba * bps;
}

static int d88_find(uint32_t r, int size)
{
    int i;
    for (i = 0; i < d88_nsec; i++)
        if (d88_sec[i].r == r && (int)d88_sec[i].size == size) return i;
    return -1;
}

static int d88_lba(uint32_t lba, int *ix)
{
    uint32_t tl, sec;
    int k, n, sz;
    if (spt <= 0 || heads <= 0) return 0;
    tl = lba / (uint32_t)spt;
    sec = lba % (uint32_t)spt;
    d88_load((int)(tl / (uint32_t)heads * 2 + tl % (uint32_t)heads));
    ix[0] = d88_find(sec + 1, bps);
    if (ix[0] >= 0) return 1;
    sz = d88_nsec ? (int)d88_sec[0].size : 0;
    if (sz < 128 || sz >= bps || bps % sz) return 0;
    n = bps / sz;
    for (k = 0; k < n; k++) {
        ix[k] = d88_find(sec * (uint32_t)n + (uint32_t)k + 1, sz);
        if (ix[k] < 0) return 0;
    }
    return n;
}

static int vol_flag(uint32_t lba)
{
    if (g_d88) {
        int ix[D88_SPLIT], k, n = d88_lba(lba, ix);
        if (!n) return 2;
        for (k = 0; k < n; k++) {
            uint32_t e = d88_cum[d88_cur] + (uint32_t)ix[k];
            if (d88_sec[ix[k]].status != 0 || (imh_bad && e < imh_n && imh_bad[e])) return 1;
        }
        return 0;
    } else {
        int64_t off = lba_off(lba);
        if (off + bps > g_fsize) return 2;
        if (imh_bad && imh_ssz) {
            int64_t a = off / imh_ssz, b = (off + bps - 1) / imh_ssz;
            for (; a <= b; a++)
                if ((uint64_t)a < imh_n && imh_bad[a]) return 1;
        }
        return 0;
    }
}

static int vol_read(uint32_t lba, void *buf)
{
    int fl = vol_flag(lba);
    memset(buf, 0, (size_t)bps);
    if (fl == 2) return 2;
    if (g_d88) {
        int ix[D88_SPLIT], k, n = d88_lba(lba, ix), sz = bps / n;
        for (k = 0; k < n; k++)
            if (!rd_at(d88_sec[ix[k]].off, (uint8_t *)buf + k * sz, (size_t)sz)) return 2;
    } else {
        if (!rd_at(lba_off(lba), buf, (size_t)bps)) return 2;
    }
    return fl;
}

static void lba_str(uint32_t lba, char *out, size_t sz)
{
    if (spt > 0 && heads > 0) {
        uint32_t tl = lba / (uint32_t)spt;
        snprintf(out, sz, "%u(C%u H%u S%u)", lba, tl / (uint32_t)heads, tl % (uint32_t)heads, lba % (uint32_t)spt + 1);
    } else {
        snprintf(out, sz, "%u", lba);
    }
}

static int pow2(unsigned v) { return v && !(v & (v - 1)); }

static int bpb_parse(const uint8_t *s, size_t n)
{
    unsigned b, c, r, nf, re, md;
    uint32_t t16, t32, f16, f32;
    if (n < 64) return 0;
    if (s[0] != 0xEB && s[0] != 0xE9) return 0;
    b = le16(s + 0x0B); c = s[0x0D]; r = le16(s + 0x0E); nf = s[0x10]; re = le16(s + 0x11);
    t16 = le16(s + 0x13); md = s[0x15]; f16 = le16(s + 0x16); t32 = le32(s + 0x20); f32 = le32(s + 0x24);
    if (b < 128 || b > 4096 || !pow2(b) || !c || !pow2(c) || !r || nf < 1 || nf > 4 || md < 0xE5) return 0;
    if (!(t16 || t32) || !(f16 || f32)) return 0;
    bps = (int)b; spc = (int)c; res = (int)r; nfats = (int)nf; rootent = (int)re; media = (int)md;
    tot = t16 ? t16 : t32;
    spf = f16 ? f16 : f32;
    spt = (int)le16(s + 0x18);
    heads = (int)le16(s + 0x1A);
    root_clu = le32(s + 0x2C);
    return 1;
}

static const struct { int bps, total, spc, res, nfats, rootent, media, spf, spt, heads; } std_fmt[] = {
    { 1024, 1232, 1, 1, 2, 192, 0xFE, 2, 8, 2 },
    {  512, 1280, 2, 1, 2, 112, 0xFB, 2, 8, 2 },
    {  512,  320, 1, 1, 2,  64, 0xFE, 1, 8, 1 },
    {  512,  360, 1, 1, 2,  64, 0xFC, 2, 9, 1 },
    {  512,  640, 2, 1, 2, 112, 0xFF, 1, 8, 2 },
    {  512,  720, 2, 1, 2, 112, 0xFD, 2, 9, 2 },
    {  512, 1440, 2, 1, 2, 112, 0xF9, 3, 9, 2 },
    {  512, 2400, 1, 1, 2, 224, 0xF9, 7, 15, 2 },
    {  512, 2880, 1, 1, 2, 224, 0xF0, 9, 18, 2 },
    {  512, 5760, 2, 1, 2, 240, 0xF0, 9, 36, 2 },
};

static int std_by(int b, uint32_t total)
{
    size_t i;
    for (i = 0; i < sizeof std_fmt / sizeof std_fmt[0]; i++)
        if (std_fmt[i].bps == b && (uint32_t)std_fmt[i].total == total) {
            bps = b; spc = std_fmt[i].spc; res = std_fmt[i].res; nfats = std_fmt[i].nfats; rootent = std_fmt[i].rootent;
            media = std_fmt[i].media; spf = (uint32_t)std_fmt[i].spf; spt = std_fmt[i].spt; heads = std_fmt[i].heads;
            tot = total; root_clu = 0;
            return 1;
        }
    return 0;
}

static const struct { const char *name; int bps, total, spc, nfats, rootent, fatid, spf, spt; } h68_fd[] = {
    { "2HD",   1024, 1232, 1, 2, 192, 0xFE, 2,  8 },
    { "2HDE",  1024, 1440, 1, 2, 192, 0xF8, 3,  9 },
    { "2HS",   1024, 1440, 1, 1, 192, 0xFB, 3,  9 },
    { "2HC",    512, 2400, 1, 2, 224, 0xF9, 7, 15 },
    { "2HQ",    512, 2880, 1, 2, 224, 0xF0, 9, 18 },
    { "2DD640", 512, 1280, 2, 2, 112, 0xFB, 2,  8 },
    { "2DD720", 512, 1440, 2, 2, 112, 0xF9, 3,  9 },
    { "2DD800", 512, 1600, 2, 2, 112, 0xE0, 3, 10 },
};
#define H68_NFD ((int)(sizeof h68_fd / sizeof h68_fd[0]))

static void geometry(void);

static int h68_fd_by(int b, uint32_t total)
{
    uint8_t t[4096];
    int i;
    for (i = 0; i < H68_NFD; i++) {
        if (h68_fd[i].bps != b || (uint32_t)h68_fd[i].total != total) continue;
        bps = b; spc = h68_fd[i].spc; res = 1; nfats = h68_fd[i].nfats; rootent = h68_fd[i].rootent;
        media = h68_fd[i].fatid; spf = (uint32_t)h68_fd[i].spf; spt = h68_fd[i].spt; heads = 2;
        tot = total; root_clu = 0;
        if (vol_read(1, t) == 0 && t[0] == h68_fd[i].fatid && t[1] == 0xFF && t[2] == 0xFF) {
            g_h68fmt = h68_fd[i].name;
            return 1;
        }
    }
    return 0;
}

static void h68_fd_name(void)
{
    int i, k = -1;
    for (i = 0; i < H68_NFD; i++)
        if (h68_fd[i].bps == bps && (uint32_t)h68_fd[i].total == tot && (k < 0 || h68_fd[i].fatid == media)) k = i;
    if (k < 0) return;
    g_h68fmt = h68_fd[k].name;
    if (spt <= 0) { spt = h68_fd[k].spt; heads = 2; }
}

static int h68_bpb_ok(unsigned b, unsigned c, unsigned nf, unsigned r, unsigned re, unsigned md, unsigned f, uint32_t t)
{
    if (b < 128 || b > 4096 || !pow2(b) || !c || !pow2(c) || nf < 1 || nf > 4 || !r || !re || !f || !t || md < 0xE0) return 0;
    if (t <= r + nf * f + (re * 32 + b - 1) / b) return 0;
    bps = (int)b; spc = (int)c; nfats = (int)nf; res = (int)r; rootent = (int)re; media = (int)md;
    spf = f; tot = t; root_clu = 0; spt = heads = 0;
    return 1;
}

static int h68_bpb_be(const uint8_t *s)
{
    uint32_t t = be16(s + 0x1A);
    if (!t) t = be32(s + 0x1E);
    if (!h68_bpb_ok(be16(s + 0x12), s[0x14], s[0x15], be16(s + 0x16), be16(s + 0x18), s[0x1C], s[0x1D], t)) return 0;
    h68_fd_name();
    return 1;
}

static int h68_bpb_le(const uint8_t *s)
{
    if (!h68_bpb_ok(le16(s + 0x0B), s[0x0D], s[0x10], le16(s + 0x0E), le16(s + 0x11), s[0x15], s[0x16], le16(s + 0x13))) return 0;
    spt = (int)be16(s + 0x17);
    heads = (int)be16(s + 0x19);
    if (spt < 1 || spt > 255 || heads < 1 || heads > 255) spt = heads = 0;
    h68_fd_name();
    return 1;
}

static int h68_floppy(int64_t base, int forced_bps, const uint8_t *s)
{
    int64_t data = g_fsize - base;
    int c[2] = { 1024, 512 }, i;
    if (forced_bps) { c[0] = forced_bps; c[1] = 0; }
    else if (g_dim >= 0) { c[0] = g_dim_bps; c[1] = 0; }
    for (i = 0; i < 2 && c[i]; i++)
        if (h68_fd_by(c[i], (uint32_t)(data / c[i]))) return 1;
    return h68_bpb_be(s) || h68_bpb_le(s);
}

static int h68_table(int64_t base, int forced_part)
{
    static const int64_t at[] = { 0x400, 0x800, 0x1000 };
    uint8_t b[512];
    int i, k, j, scsi = 0, pi = 0, first;
    int units[4];
    if (rd_at(base, b, 16) && !memcmp(b, "X68SCSI1", 8)) {
        scsi = 1;
        h68_rec = (int)be16(b + 8);
        if (h68_rec < 256 || h68_rec > 4096 || !pow2((unsigned)h68_rec)) h68_rec = 512;
    }
    for (k = 0; k < 3; k++)
        if (rd_at(base + at[k], b, 256) && !memcmp(b, "X68K", 4)) break;
    if (k == 3) return 0;
    if (!scsi) h68_rec = at[k] == 0x400 && o_fmt != FMT_SCSI ? 256 : 512;
    h68_tbl = base + at[k];
    for (i = 0; i < 15; i++) {
        const uint8_t *p = b + 16 + i * 16;
        HPart *h = &hparts[nhparts];
        if (!be32(p + 12)) break;
        memcpy(h->name, p, 8);
        h->name[8] = 0;
        h->flag = p[8];
        h->start = be32(p + 8) & 0xFFFFFF;
        h->size = be32(p + 12);
        nhparts++;
    }
    if (!nhparts) die("the Human68k partition table has no partitions");
    if (forced_part > 0) {
        if (forced_part > nhparts) die("no such partition (%d Human68k partitions)", nhparts);
        pi = forced_part - 1;
    } else {
        for (i = 0; i < nhparts; i++)
            if (!memcmp(hparts[i].name, "Human68k", 8)) { pi = i; break; }
    }
    hpart_sel = pi;
    first = o_fmt == FMT_SASI ? 256 : o_fmt == FMT_SCSI ? 1024 : (!scsi && h68_rec == 256) ? 256 : 1024;
    units[0] = first; units[1] = 1024; units[2] = 512; units[3] = 256;
    for (j = 0; j < 4; j++) {
        int64_t off = base + (int64_t)hparts[pi].start * units[j];
        if (j && units[j] == first) continue;
        if (rd_at(off, b, sizeof b) && h68_bpb_be(b)) {
            h68_unit = units[j];
            g_base = off;
            return 1;
        }
    }
    die("partition %d: no Human68k boot sector at %u", pi + 1, hparts[pi].start);
    return 0;
}

static void fs_finish(void)
{
    geometry();
    if (o_sys == SYS_HUMAN) g_h68 = 1;
    else if (o_sys == SYS_DOS) g_h68 = 0;
    if (o_fatbits) fat_bits = o_fatbits;
    g_fatbe = o_fatbe >= 0 ? o_fatbe : g_h68;
}

static void geometry(void)
{
    uint32_t rootsec = ((uint32_t)rootent * 32 + (uint32_t)bps - 1) / (uint32_t)bps;
    fat_lba = (uint32_t)res;
    root_lba = fat_lba + (uint32_t)nfats * spf;
    data_lba = root_lba + rootsec;
    nclu = tot > data_lba ? (tot - data_lba) / (uint32_t)spc : 0;
    fat_bits = nclu < 4085 ? 12 : nclu < 65525 ? 16 : 32;
    if (fat_bits == 32 && rootent != 0) fat_bits = 16;
}

static void fat_load(void)
{
    uint32_t s;
    int k;
    uint8_t *tmp = (uint8_t *)malloc((size_t)bps), *tmp2 = (uint8_t *)malloc((size_t)bps);
    fat = (uint8_t *)calloc(spf ? spf : 1, (size_t)bps);
    fat_bad = (uint8_t *)calloc(spf ? spf : 1, 1);
    for (s = 0; s < spf; s++) {
        int got = 0, first = -1;
        for (k = 0; k < nfats; k++) {
            int fl = vol_read(fat_lba + (uint32_t)k * spf + s, tmp);
            if (fl == 0) {
                if (!got) memcpy(fat + (size_t)s * (size_t)bps, tmp, (size_t)bps);
                else if (memcmp(fat + (size_t)s * (size_t)bps, tmp, (size_t)bps) != 0) fat_diff++;
                got = 1;
            } else if (first < 0) {
                first = k;
                memcpy(tmp2, tmp, (size_t)bps);
            }
        }
        if (!got) {
            fat_bad[s] = 1;
            if (first >= 0) memcpy(fat + (size_t)s * (size_t)bps, tmp2, (size_t)bps);
        }
    }
    free(tmp);
    free(tmp2);
}

static uint32_t fat_get(uint32_t c, int *badsec)
{
    uint32_t o, v;
    if (fat_bits == 12) {
        o = c + c / 2;
        if (o + 1 >= spf * (uint32_t)bps) return 0xFFF;
        if (fat_bad[o / (uint32_t)bps] || fat_bad[(o + 1) / (uint32_t)bps]) *badsec = 1;
        v = le16(fat + o);
        return (c & 1) ? v >> 4 : v & 0xFFF;
    }
    o = c * (fat_bits == 16 ? 2 : 4);
    if (o + 3 >= spf * (uint32_t)bps) return 0xFFFFFFF;
    if (fat_bad[o / (uint32_t)bps]) *badsec = 1;
    if (fat_bits == 16) return g_fatbe ? be16(fat + o) : le16(fat + o);
    return le32(fat + o) & 0x0FFFFFFF;
}

static int is_eoc(uint32_t v) { return fat_bits == 12 ? v >= 0xFF8 : fat_bits == 16 ? v >= 0xFFF8 : v >= 0x0FFFFFF8; }
static int is_badclu(uint32_t v) { return fat_bits == 12 ? v == 0xFF7 : fat_bits == 16 ? v == 0xFFF7 : v == 0x0FFFFFF7; }

#define D_SECTOR  1
#define D_UNREAD  2
#define D_CHAIN   4
#define D_FAT     8
#define D_DIR     16
#define D_LOOP    32

typedef struct {
    int flags;
    uint32_t nbad;
    uint32_t first[4];
    uint32_t chain_at;
    int longer;
} FStat;

static uint32_t clu_lba(uint32_t c) { return data_lba + (c - 2) * (uint32_t)spc; }

static void chain_walk(uint32_t first, uint32_t need, FStat *st, FILE *out, uint32_t size)
{
    uint32_t c = first, n = 0, s, left = size;
    uint8_t *buf = out ? (uint8_t *)malloc((size_t)bps) : NULL;
    while (!need || n < need) {
        int badfat = 0;
        uint32_t next;
        if (c < 2 || c >= nclu + 2) {
            st->flags |= D_CHAIN;
            st->chain_at = c;
            break;
        }
        if (n > nclu) { st->flags |= D_LOOP; break; }
        for (s = 0; s < (uint32_t)spc; s++) {
            uint32_t lba = clu_lba(c) + s;
            int fl;
            if (out) {
                size_t put;
                fl = vol_read(lba, buf);
                put = left < (uint32_t)bps ? left : (size_t)bps;
                if (put) fwrite(buf, 1, put, out);
                left -= (uint32_t)put;
            } else {
                fl = vol_flag(lba);
            }
            if (fl) {
                st->flags |= fl == 1 ? D_SECTOR : D_UNREAD;
                if (st->nbad < 4) st->first[st->nbad] = lba;
                st->nbad++;
            }
            if (out && left == 0 && need) {  }
        }
        n++;
        next = fat_get(c, &badfat);
        if (badfat) st->flags |= D_FAT;
        if (need && n >= need) {
            if (!is_eoc(next)) st->longer = 1;
            break;
        }
        if (is_eoc(next)) {
            if (need) { st->flags |= D_CHAIN; st->chain_at = c; }
            break;
        }
        if (next == 0 || is_badclu(next)) { st->flags |= D_CHAIN; st->chain_at = c; break; }
        c = next;
    }
    free(buf);
}

typedef struct {
    char     name[96];
    char     lname[768];
    int      attr;
    uint32_t clu, size;
    uint16_t date, time;
    int      dirbad;
} Entry;

#define A_DIR 0x10
#define A_VOL 0x08

static uint8_t lfn_sum(const uint8_t *n)
{
    uint8_t s = 0;
    int i;
    for (i = 0; i < 11; i++) s = (uint8_t)(((s & 1) ? 0x80 : 0) + (s >> 1) + n[i]);
    return s;
}

#ifdef _WIN32
static void lfn_text(const uint16_t *u, int n, char *out, size_t outsz)
{
    wchar_t w[264];
    int nw = 0, r, utf8 = GetACP() == CP_UTF8;
    while (nw < n && u[nw] && u[nw] != 0xFFFF) { w[nw] = (wchar_t)u[nw]; nw++; }
    r = WideCharToMultiByte(CP_ACP, utf8 ? 0 : WC_NO_BEST_FIT_CHARS, w, nw, out, (int)outsz - 1, utf8 ? NULL : "_", NULL);
    out[r > 0 ? r : 0] = 0;
}
#else
static void utf8_put(char **p, char *end, uint32_t cp)
{
    if (cp < 0x80) { if (*p < end) *(*p)++ = (char)cp; }
    else if (cp < 0x800) { if (*p + 1 < end) { *(*p)++ = (char)(0xC0 | cp >> 6); *(*p)++ = (char)(0x80 | (cp & 63)); } }
    else if (cp < 0x10000) { if (*p + 2 < end) { *(*p)++ = (char)(0xE0 | cp >> 12); *(*p)++ = (char)(0x80 | ((cp >> 6) & 63)); *(*p)++ = (char)(0x80 | (cp & 63)); } }
    else { if (*p + 3 < end) { *(*p)++ = (char)(0xF0 | cp >> 18); *(*p)++ = (char)(0x80 | ((cp >> 12) & 63)); *(*p)++ = (char)(0x80 | ((cp >> 6) & 63)); *(*p)++ = (char)(0x80 | (cp & 63)); } }
}

static void lfn_text(const uint16_t *u, int n, char *out, size_t outsz)
{
    char *p = out, *end = out + outsz - 1;
    int k;
    for (k = 0; k < n && u[k] && u[k] != 0xFFFF; k++) {
        uint32_t cp = u[k];
        if (cp >= 0xD800 && cp < 0xDC00 && k + 1 < n && u[k + 1] >= 0xDC00 && u[k + 1] < 0xE000) {
            cp = 0x10000 + ((cp - 0xD800) << 10) + (u[k + 1] - 0xDC00);
            k++;
        }
        utf8_put(&p, end, cp);
    }
    *p = 0;
}
#endif

static void to_name(const uint8_t *e, char *out)
{
    int i, n = 0;
    for (i = 0; i < 8 && e[i] != ' '; i++) out[n++] = (char)(i == 0 && e[0] == 0x05 ? 0xE5 : e[i]);
    if (g_h68 && n == 8) {
        for (i = 12; i < 22 && e[i] != 0; i++) out[n++] = (char)e[i];
        while (n > 8 && out[n - 1] == ' ') n--;
    }
    if (e[8] != ' ') {
        out[n++] = '.';
        for (i = 8; i < 11 && e[i] != ' '; i++) out[n++] = (char)e[i];
    }
    out[n] = 0;
}

static uint8_t *dir_load(uint32_t clu, uint32_t *nent, uint8_t **ebad)
{
    uint32_t nsec = 0, cap = 64, s;
    uint8_t *buf = (uint8_t *)malloc((size_t)cap * (size_t)bps), *bad = (uint8_t *)calloc(cap, 1);
    if (clu == 0 && fat_bits != 32) {
        uint32_t rs = ((uint32_t)rootent * 32 + (uint32_t)bps - 1) / (uint32_t)bps;
        buf = (uint8_t *)realloc(buf, (size_t)rs * (size_t)bps + 1);
        bad = (uint8_t *)realloc(bad, rs + 1);
        for (s = 0; s < rs; s++) bad[s] = (uint8_t)(vol_read(root_lba + s, buf + (size_t)s * (size_t)bps) != 0);
        nsec = rs;
    } else {
        uint32_t c = clu ? clu : root_clu, guard = 0;
        while (c >= 2 && c < nclu + 2 && guard++ <= nclu) {
            int badfat = 0;
            uint32_t next;
            if (nsec + (uint32_t)spc > cap) {
                cap = (nsec + (uint32_t)spc) * 2;
                buf = (uint8_t *)realloc(buf, (size_t)cap * (size_t)bps);
                bad = (uint8_t *)realloc(bad, cap);
            }
            for (s = 0; s < (uint32_t)spc; s++, nsec++)
                bad[nsec] = (uint8_t)(vol_read(clu_lba(c) + s, buf + (size_t)nsec * (size_t)bps) != 0);
            next = fat_get(c, &badfat);
            if (is_eoc(next) || next == 0 || is_badclu(next)) break;
            c = next;
        }
    }
    *nent = nsec * (uint32_t)bps / 32;
    *ebad = bad;
    return buf;
}

static const char *o_dir = "";
static int  o_skipbad, o_lower, o_lfn, o_quiet, o_imgdir;
static const char *o_paths[64];
static int  o_npaths;
static int  mode_get, mode_list, mode_check;
static uint32_t n_files, n_dirs, n_bad, n_written;

static void damage_text(const FStat *st, char *out, size_t sz)
{
    char t[64], l[256] = "";
    uint32_t i;
    out[0] = 0;
    if (st->flags & D_SECTOR) strncat(out, "error sector ", sz - strlen(out) - 1);
    if (st->flags & D_UNREAD) strncat(out, "missing sector ", sz - strlen(out) - 1);
    if (st->flags & D_CHAIN) {
        snprintf(t, sizeof t, "broken chain(cluster %u) ", st->chain_at);
        strncat(out, t, sz - strlen(out) - 1);
    }
    if (st->flags & D_LOOP) strncat(out, "chain loop ", sz - strlen(out) - 1);
    if (st->flags & D_FAT) strncat(out, "FAT error ", sz - strlen(out) - 1);
    if (st->flags & D_DIR) strncat(out, "directory error ", sz - strlen(out) - 1);
    for (i = 0; i < st->nbad && i < 4; i++) {
        char one[48];
        lba_str(st->first[i], one, sizeof one);
        strncat(l, i ? "," : "", sizeof l - strlen(l) - 1);
        strncat(l, one, sizeof l - strlen(l) - 1);
    }
    if (st->nbad) {
        snprintf(t, sizeof t, "[%u sectors: ", st->nbad);
        strncat(out, t, sz - strlen(out) - 1);
        strncat(out, l, sz - strlen(out) - 1);
        strncat(out, st->nbad > 4 ? ",...]" : "]", sz - strlen(out) - 1);
    }
}

static int path_wanted(const char *p)
{
    int i;
    size_t n = strlen(p);
    if (o_npaths == 0) return 1;
    for (i = 0; i < o_npaths; i++) {
        size_t m = strlen(o_paths[i]);
        if (m <= n && strncasecmp_x(p, o_paths[i], m) == 0 && (n == m || p[m] == '/')) return 1;
        if (n < m && strncasecmp_x(o_paths[i], p, n) == 0 && o_paths[i][n] == '/') return 1;
    }
    return 0;
}

static int strncasecmp_x(const char *a, const char *b, size_t n)
{
    size_t i;
    for (i = 0; i < n; i++) {
        int x = toupper((unsigned char)a[i]), y = toupper((unsigned char)b[i]);
        if (x != y) return x - y;
        if (!x) break;
    }
    return 0;
}

static void mkdirs(const char *path)
{
    char tmp[2048];
    size_t i;
    snprintf(tmp, sizeof tmp, "%s", path);
    for (i = 1; tmp[i]; i++)
        if (tmp[i] == '/' || tmp[i] == '\\') {
            char ch = tmp[i];
            tmp[i] = 0;
            MKDIR(tmp);
            tmp[i] = ch;
        }
    MKDIR(tmp);
}

static void set_time(const char *path, uint16_t date, uint16_t time_)
{
    struct tm tmv;
    time_t t;
    UTIMBUF ub;
    if (!date) return;
    memset(&tmv, 0, sizeof tmv);
    tmv.tm_year = (date >> 9) + 80;
    tmv.tm_mon = ((date >> 5) & 15) - 1;
    tmv.tm_mday = date & 31;
    tmv.tm_hour = time_ >> 11;
    tmv.tm_min = (time_ >> 5) & 63;
    tmv.tm_sec = (time_ & 31) * 2;
    tmv.tm_isdst = -1;
    if (tmv.tm_mon < 0 || tmv.tm_mon > 11 || tmv.tm_mday < 1) return;
    t = mktime(&tmv);
    if (t == (time_t)-1) return;
    ub.actime = ub.modtime = t;
    UTIME(path, &ub);
}

static void walk(uint32_t dirclu, const char *rel, const char *outdir, int depth)
{
    uint32_t nent, i;
    uint8_t *ebad, *d = dir_load(dirclu, &nent, &ebad);
    char lfn[768];
    uint16_t lfnu[260];
    int lfn_n = 0, lfn_sum_v = -1, lfn_ok = 0;
    for (i = 0; i < nent; i++) {
        const uint8_t *e = d + (size_t)i * 32;
        Entry en;
        char name[32], shown[1024], full[2048], rp[2048];
        FStat st;
        int wanted;
        if (e[0] == 0x00) break;
        if (e[0] == 0xE5) { lfn_n = 0; lfn_ok = 0; continue; }
        if (e[11] == 0x0F) {
            int ord = e[0] & 0x1F, k;
            static const int pos[13] = { 1, 3, 5, 7, 9, 14, 16, 18, 20, 22, 24, 28, 30 };
            if (e[0] & 0x40) { memset(lfnu, 0, sizeof lfnu); lfn_n = 0; lfn_ok = 1; lfn_sum_v = e[13]; }
            if (!lfn_ok || ord < 1 || ord > 20 || e[13] != lfn_sum_v) { lfn_ok = 0; continue; }
            for (k = 0; k < 13; k++) lfnu[(ord - 1) * 13 + k] = (uint16_t)le16(e + pos[k]);
            if ((ord) * 13 > lfn_n) lfn_n = ord * 13;
            continue;
        }
        if (e[11] & A_VOL) { lfn_n = 0; lfn_ok = 0; continue; }
        memset(&en, 0, sizeof en);
        to_name(e, name);
        if (!strcmp(name, ".") || !strcmp(name, "..")) { lfn_n = 0; lfn_ok = 0; continue; }
        sjis_host(name, en.name, sizeof en.name);
        en.attr = e[11];
        en.time = (uint16_t)le16(e + 22);
        en.date = (uint16_t)le16(e + 24);
        en.clu = le16(e + 26) | (fat_bits == 32 && !g_h68 ? le16(e + 20) << 16 : 0);
        en.size = le32(e + 28);
        en.dirbad = ebad[(size_t)i * 32 / (size_t)bps];
        lfn[0] = 0;
        if (lfn_ok && lfn_n && lfn_sum_v == lfn_sum(e))
            lfn_text(lfnu, lfn_n, lfn, sizeof lfn);
        lfn_n = 0; lfn_ok = 0;
        snprintf(en.lname, sizeof en.lname, "%s", lfn);
        snprintf(shown, sizeof shown, "%s", (o_lfn && en.lname[0]) ? en.lname : en.name);
        if (o_lower && !(o_lfn && en.lname[0])) {
            char *p;
            for (p = shown; *p; p++) *p = (char)tolower((unsigned char)*p);
        }
        snprintf(rp, sizeof rp, "%s%s%s", rel, rel[0] ? "/" : "", shown);
        wanted = path_wanted(rp);
        if (!wanted) continue;
        snprintf(full, sizeof full, "%s%s%s", outdir, outdir[0] ? "/" : "", shown);
        memset(&st, 0, sizeof st);
        if (en.dirbad) st.flags |= D_DIR;
        if (en.attr & A_DIR) {
            n_dirs++;
            if (mode_list) printf("%*s%-14s <DIR>  %04d-%02d-%02d %02d:%02d%s\n", depth * 2, "", shown,
                                  1980 + (en.date >> 9), (en.date >> 5) & 15, en.date & 31, en.time >> 11, (en.time >> 5) & 63,
                                  en.dirbad ? "  [DAMAGED: directory error]" : "");
            if (en.dirbad && !mode_list) { fprintf(stderr, "damaged: %s/ (directory error)\n", rp); n_bad++; }
            if (mode_get) mkdirs(full);
            if (en.clu >= 2) walk(en.clu, rp, full, depth + 1);
            if (mode_get) set_time(full, en.date, en.time);
            continue;
        }
        n_files++;
        {
            uint32_t cb = (uint32_t)spc * (uint32_t)bps;
            uint32_t need = en.size ? (en.size + cb - 1) / cb : 0;
            int damaged;
            char dt[512];
            if (need) chain_walk(en.clu, need, &st, NULL, 0);
            damaged = st.flags != 0;
            damage_text(&st, dt, sizeof dt);
            if (damaged) n_bad++;
            if (mode_list) printf("%*s%-14s %9u  %04d-%02d-%02d %02d:%02d%s%s%s\n", depth * 2, "", shown, en.size,
                                  1980 + (en.date >> 9), (en.date >> 5) & 15, en.date & 31, en.time >> 11, (en.time >> 5) & 63,
                                  damaged ? "  [DAMAGED: " : "", damaged ? dt : "", damaged ? "]" : "");
            else if (damaged && !o_quiet) fprintf(stderr, "damaged: %s  %s\n", rp, dt);
            if (mode_get) {
                if (damaged && o_skipbad) {
                    fprintf(stderr, "skipped: %s\n", rp);
                } else {
                    FILE *o = fopen(full, "wb");
                    FStat st2;
                    if (!o) { fprintf(stderr, "can't write: %s\n", full); continue; }
                    memset(&st2, 0, sizeof st2);
                    if (need) chain_walk(en.clu, need, &st2, o, en.size);
                    fclose(o);
                    set_time(full, en.date, en.time);
                    n_written++;
                    if (!o_quiet && !mode_list) printf("%s%s\n", full, damaged ? "  (DAMAGED)" : "");
                }
            }
        }
    }
    free(d);
    free(ebad);
}

typedef struct { int type; uint32_t start, sectors; } Part;
static Part parts[4];
static int  nparts;

static int mbr_parts(const uint8_t *s)
{
    int i, n = 0;
    if (s[510] != 0x55 || s[511] != 0xAA) return 0;
    for (i = 0; i < 4; i++) {
        const uint8_t *p = s + 446 + i * 16;
        int t = p[4];
        if (p[0] != 0 && p[0] != 0x80) return 0;
        if (t == 1 || t == 4 || t == 6 || t == 0x0B || t == 0x0C || t == 0x0E || t == 0x11 || t == 0x14 || t == 0x16 || t == 0x1B || t == 0x1C || t == 0x1E) {
            parts[n].type = t; parts[n].start = le32(p + 8); parts[n].sectors = le32(p + 12);
            n++;
        } else if (t != 0) {
        }
    }
    return n;
}

static void open_image(const char *img, int64_t forced_off, int forced_part, int forced_bps)
{
    uint8_t s[4096];
    int64_t base = forced_off >= 0 ? forced_off : 0;
    if (!g_mem) {
        g_fp = fopen(img, "rb");
        if (!g_fp) die("can't open: %s", img);
        if (SEEK64(g_fp, 0) != 0) die("seek failed");
    }
    if (!g_mem) {
        int64_t sz = 0;
        uint8_t tmp[65536];
        size_t n;
        FILE *f = g_fp;
#ifdef _WIN32
        _fseeki64(f, 0, SEEK_END);
        sz = _ftelli64(f);
#else
        fseeko(f, 0, SEEK_END);
        sz = ftello(f);
#endif
        (void)tmp; (void)n;
        g_fsize = sz;
    }
    if ((o_fmt == FMT_AUTO || o_fmt == FMT_DIM) && !dim_mem() && o_fmt == FMT_DIM) die("not a DIM image");
    g_d88 = (o_fmt == FMT_AUTO || o_fmt == FMT_D88) && g_dim < 0 ? d88_probe() : 0;
    if (o_fmt == FMT_D88 && !g_d88) die("not a D88 image");
    if (g_d88 && forced_off < 0 && fm11_d88_mem())
        g_d88 = 0;
    if (g_d88) {
        uint8_t b[4096];
        int t, found = 0;
        d88_count();
        for (t = 0; t < d88_ntrk && !found; t++) {
            d88_load(t);
            if (d88_nsec > 0 && d88_sec[0].size >= 128) {
                bps = (int)d88_sec[0].size; spt = d88_nsec; heads = 2; found = 1;
            }
        }
        if (!found) die("no sectors in the D88 image");
        {
            int cyls = 0;
            for (t = 0; t < d88_ntrk; t++) if (d88_toff[t]) cyls = t / 2 + 1;
            tot = (uint32_t)cyls * 2 * (uint32_t)spt;
        }
        if (!(vol_read(0, b) < 2 && bpb_parse(b, (size_t)bps))) {
            int ok = 0;
            if (o_sys == SYS_HUMAN || (o_sys == SYS_AUTO && b[0] == 0x60)) {
                int b0 = bps, s0 = spt;
                uint32_t t0 = tot;
                ok = h68_fd_by(bps, tot) || h68_bpb_be(b) || h68_bpb_le(b);
                if (ok) g_h68 = 1;
                else { bps = b0; spt = s0; heads = 2; tot = t0; }
            }
            if (!ok) {
                ok = std_by(bps, tot);
                if (ok && b[0] == 0x60) g_h68 = 1;
            }
            if (!ok) {
                heads = 1;
                ok = std_by(bps, (uint32_t)(tot / 2));
                if (ok) tot = tot / 2;
            }
            if (!ok) die("D88: no BPB and not a standard format (sector %d bytes, %d sectors per track, %u sectors)", bps, spt, tot);
        } else {
            if (spt <= 0 || heads <= 0) { spt = d88_nsec; heads = 2; }
        }
        fs_finish();
        return;
    }
    {
        const char *dot = strrchr(img, '.');
        if (forced_off < 0 && dot && (!strcmp(dot, ".hdi") || !strcmp(dot, ".HDI")) && rd_at(0, s, 32)) {
            uint32_t hs = le32(s + 8);
            if (hs >= 32 && hs <= 65536) base = hs;
        }
    }
    g_base = base;
    {
        int n = 0, tryb[3], i, ok = 0;
        size_t rd = sizeof s;
        if (!rd_at(base, s, 512)) die("the image is too small");
        if (g_fsize - base >= (int64_t)rd) rd_at(base, s, rd); else rd = 512;
        if (forced_bps) { bps = forced_bps; }
        if (o_fmt < FMT_SASI && bpb_parse(s, rd)) {
            ok = 1;
            if (forced_off < 0 && base == 0 && bps == 512 && (g_fm11t1 || fm11_track(g_fsize)))
                g_fm11off = 3328 + (g_fm11t1 ? g_fm11t1 : fm11_track(g_fsize));
        } else if (o_fmt < FMT_SASI && (n = mbr_parts(s)) > 0) {
            int pi = forced_part > 0 ? forced_part - 1 : 0;
            nparts = n;
            if (pi >= n) die("no such partition (%d FAT partitions)", n);
            g_base = base + (int64_t)parts[pi].start * 512;
            if (!rd_at(g_base, s, 512) || !bpb_parse(s, 512)) die("partition %d: no FAT boot sector at the sector %u", pi + 1, parts[pi].start);
            ok = 1;
        } else if (o_sys != SYS_DOS && h68_table(base, forced_part)) {
            ok = 1;
            g_h68 = 1;
        } else if (o_fmt >= FMT_SASI) {
            if (forced_off < 0 || forced_part > 0 || !h68_bpb_be(s)) die("no Human68k partition table (X68K)");
            ok = 1;
            g_h68 = 1;
        } else if (o_sys != SYS_DOS && (s[0] == 0x60 || o_sys == SYS_HUMAN) && h68_floppy(base, forced_bps, s)) {
            ok = 1;
            g_h68 = 1;
        }
        (void)tryb; (void)i;
        if (!ok) {
            int64_t data = g_fsize - base;
            if (!(forced_bps ? std_by(forced_bps, (uint32_t)(data / forced_bps)) :
                  (std_by(512, (uint32_t)(data / 512)) || std_by(1024, (uint32_t)(data / 1024)))))
                die("no FAT boot sector (BPB) and not a standard floppy size (%lld bytes): try -o OFFSET / -p N / -s SECSIZE", (long long)data);
            if (s[0] == 0x60) g_h68 = 1;
        }
        fs_finish();
        if (spt <= 0 && g_dim >= 0) { spt = g_dim_spt; heads = 2; }
        if (spt <= 0 && g_imi.spt) spt = g_imi.spt;
        if (heads <= 0 && g_imi.heads) heads = g_imi.heads;
        if (fat_bits == 12 && rootent == 0) die("not a FAT12/16 volume");
    }
}

static void imh_setup(const char *img, const char *given)
{
    char name[1024];
    int64_t data;
    if (given) {
        snprintf(name, sizeof name, "%s", given);
        imh_read(name);
    } else if (z_imh) {
        imh_parse(z_imh, z_imh_len, "(in the zip)");
    } else if (g_mem || !imh_exists(img, name, sizeof name)) {
        return;
    } else {
        imh_read(name);
    }
    data = g_fsize - g_base;
    if (g_fm11off && !g_d88 && imh_n) {
        int64_t trk = g_fm11off - 3328;
        int ss = trk == 6656 ? 256 : trk == 7680 ? 512 : 1024;
        uint32_t spt1 = (uint32_t)(trk / ss), i, k, u = 0;
        if (imh_n == 26 + 153 * spt1) {
            uint8_t *nb = (uint8_t *)calloc((size_t)(g_fsize / 128 + 1), 1);
            if (!nb) die("out of memory");
            for (i = 0; i < imh_n; i++)
                for (k = 0; k < (i < 26 ? 1u : (uint32_t)ss / 128); k++)
                    nb[u++] = imh_bad[i];
            free(imh_bad);
            imh_bad = nb;
            imh_n = u;
            imh_ssz = 128;
            return;
        }
    }
    if (g_d88) {
        imh_ssz = 0;
    } else if (imh_n && g_imi.imh_ssz) {
        imh_ssz = g_imi.imh_ssz;
    } else if (imh_n) {
        int64_t sz = data / (int64_t)imh_n;
        if (data % (int64_t)imh_n == 0 && pow2((unsigned)sz) && sz >= 128 && sz <= 8192) {
            imh_ssz = (uint32_t)sz;
        } else {
            imh_ssz = (uint32_t)bps;
            fprintf(stderr, "msdosImg2file: warning: %s has %u sectors, the image %lld bytes: assuming %d-byte sectors\n", name, imh_n, (long long)data, bps);
        }
    }
}

static void do_info(const char *img)
{
    int i;
    printf("image      : %s (%lld bytes)%s\n", img, (long long)g_fsize, g_d88 ? "  D88/D77 container" : "");
    if (!g_d88 && g_base) printf("volume at  : byte %lld\n", (long long)g_base);
    if (g_fm11off) printf("layout     : FM-11 2HD (track 0: 26 x 128 FM; sector 0 = the first 512 bytes, 1- from byte %lld)\n", (long long)g_fm11off);
    if (nparts) {
        for (i = 0; i < nparts; i++) printf("partition %d: type %02X, sector %u, %u sectors\n", i + 1, parts[i].type, parts[i].start, parts[i].sectors);
    }
    if (g_dim >= 0)
        printf("container  : DIM type %02X (%d x %d bytes per track), %d tracks, %d stored\n", g_dim, g_dim_spt, g_dim_bps, g_dim_ntrk, g_dim_nsaved);
    if (h68_tbl >= 0) {
        printf("X68K table : byte %lld, %d-byte records, partition unit %d bytes\n", (long long)h68_tbl, h68_rec, h68_unit);
        for (i = 0; i < nhparts; i++) {
            char nm[9];
            int k;
            for (k = 0; k < 9; k++) nm[k] = (char)(hparts[i].name[k] && (unsigned char)hparts[i].name[k] < 0x20 ? '.' : hparts[i].name[k]);
            printf("partition %d: %-8s flag %02X, start %u, size %u%s\n", i + 1, nm, hparts[i].flag, hparts[i].start, hparts[i].size, i == hpart_sel ? "  (used)" : "");
        }
    }
    if (g_h68) printf("system     : Human68k%s%s\n", g_h68fmt ? " " : "", g_h68fmt ? g_h68fmt : "");
    printf("FAT type   : FAT%d%s, %u clusters of %d sectors\n", fat_bits, fat_bits == 16 && g_fatbe ? " (big-endian)" : "", nclu, spc);
    printf("sector     : %d bytes, %u sectors, media %02X\n", bps, tot, media);
    printf("geometry   : %d sectors/track, %d heads\n", spt, heads);
    printf("layout     : reserved %d, FATs %d x %u sectors (LBA %u), root %d entries (LBA %u), data from LBA %u\n",
           res, nfats, spf, fat_lba, rootent, root_lba, data_lba);
    if (imh_bad) printf("error info : %s: %u sectors, %u error sectors\n", imh_name, imh_n, imh_nbad);
    if (g_imi.have) {
        char *copy = strdup(g_imi_text), *ln;
        printf("image info : %s\n", g_imi.name);
        for (ln = strtok(copy, "\n"); ln; ln = strtok(NULL, "\n")) {
            char *p = trim(ln);
            if (*p && *p != ';' && *p != '#') printf("    %s\n", p);
        }
        free(copy);
    }
    if (g_d88) {
        int t;
        uint32_t nb = 0, ns = 0;
        for (t = 0; t < d88_ntrk; t++) {
            int k;
            d88_cur = -1;
            d88_load(t);
            for (k = 0; k < d88_nsec; k++) { ns++; if (d88_sec[k].status) nb++; }
        }
        printf("D88 status : %u sectors, %u with an error status\n", ns, nb);
    }
    if (fat_diff) printf("warning    : %u FAT sectors differ between the FAT copies\n", fat_diff);
}

static void help(void)
{
    fputs("msdosImg2file v" VERSION "  MS-DOS / Human68k (FAT) disk image -> files,\n"
          "                     with a damage check.  " __DATE__ "\n"
          "\n"
          "Usage> msdosImg2file command [option] image [path ...]\n"
          "  command: tree | ls   list the files (a tree)\n"
          "           get         write the files to a directory\n"
          "           check       only check (exit 2: damaged)\n"
          "           info        the geometry, the BPB, the error info\n"
          "  image:   raw image (floppy, hard disk with an MBR, a bare FAT volume),\n"
          "           D88 / D77 / D68,\n"
          "           X68000: XDF / DIM / 2HC / 2HQ / 2DD,\n"
          "           SASI (HDF) / SCSI (HDS) hard disk\n"
          "  option:  -o#     byte offset of the volume, or of a disk with an MBR /\n"
          "                   X68K table, in the image (not for D88)\n"
          "           -p#     the partition of an MBR (1-4, FAT ones counted) or of\n"
          "                   an X68K table (1-15); default 1\n"
          "                   (an error for an image without a partition table)\n"
          "                   (X68K: the first \"Human68k\" one)\n"
          "           -s#     the sector size (for an image without a BPB: 512 | 1024)\n"
          "           -fFMT   the image format: auto | raw | d88 | dim | sasi | scsi\n"
          "                   (default auto)\n"
          "           -xSYS   the file system: auto | dos | human\n"
          "                   (human: Human68k names, FAT16 big-endian)\n"
          "           -bFAT   the FAT: 12 | 16 | 32 | 16le | 16be\n"
          "                   (default: by the cluster count)\n"
          "           -dDIR   output directory (get)\n"
          "           -D      get: write into a directory named after the image\n"
          "                   (IMAGE.d77 -> IMAGE; in DIR of -d, or in the current one)\n"
          "           -eIMH   the error sector information file (.imh);\n"
          "                   default: IMAGE.imh if it exists\n"
          "           -iIMI   the image information file (.imi: how the image was made);\n"
          "                   default: IMAGE.imi if it exists\n"
          "                   (the order: the command line, the .imi, the detection)\n"
          "           -k      get: do not write the damaged files\n"
          "           -l      lower case file names     -L  use the long file names\n"
          "           -q      quiet\n"
          "  path:   files / directories of the image to get (default: everything)\n"
          "  exit status: 0 ok, 1 error, 2 damaged files found\n", stderr);
    exit(1);
}

int main(int argc, char *argv[])
{
    const char *cmd = NULL, *img = NULL, *errf = NULL, *imif = NULL;
    char imhpath[1024], imipath[1024], imgdir[1024];
    int64_t off = -1;
    int part = 0, ssz = 0, i, is_zip = 0, off_cmd;
    for (i = 1; i < argc; i++) {
        const char *p = argv[i];
        if (p[0] == '-' && p[1]) {
            const char *v = p + 2;
            switch (p[1]) {
            case 'o': if (!*v && i + 1 < argc) v = argv[++i]; off = strtoll(v, 0, 0); break;
            case 'p': if (!*v && i + 1 < argc) v = argv[++i]; part = (int)strtol(v, 0, 0); break;
            case 's': if (!*v && i + 1 < argc) v = argv[++i]; ssz = (int)strtol(v, 0, 0); break;
            case 'f':
                if (!*v && i + 1 < argc) v = argv[++i];
                if (!strncasecmp_x(v, "auto", 5)) o_fmt = FMT_AUTO;
                else if (!strncasecmp_x(v, "raw", 4) || !strncasecmp_x(v, "img", 4) || !strncasecmp_x(v, "xdf", 4)) o_fmt = FMT_RAW;
                else if (!strncasecmp_x(v, "d88", 4) || !strncasecmp_x(v, "d77", 4)) o_fmt = FMT_D88;
                else if (!strncasecmp_x(v, "dim", 4)) o_fmt = FMT_DIM;
                else if (!strncasecmp_x(v, "sasi", 5) || !strncasecmp_x(v, "hdf", 4)) o_fmt = FMT_SASI;
                else if (!strncasecmp_x(v, "scsi", 5) || !strncasecmp_x(v, "hds", 4)) o_fmt = FMT_SCSI;
                else help();
                break;
            case 'x':
                if (!*v && i + 1 < argc) v = argv[++i];
                if (!strncasecmp_x(v, "auto", 5)) o_sys = SYS_AUTO;
                else if (!strncasecmp_x(v, "dos", 4) || !strncasecmp_x(v, "msdos", 6)) o_sys = SYS_DOS;
                else if (!strncasecmp_x(v, "human", 6) || !strncasecmp_x(v, "human68k", 9) || !strncasecmp_x(v, "h68", 4)) o_sys = SYS_HUMAN;
                else help();
                break;
            case 'b':
                if (!*v && i + 1 < argc) v = argv[++i];
                o_fatbits = (int)strtol(v, 0, 10);
                if (o_fatbits != 12 && o_fatbits != 16 && o_fatbits != 32) help();
                if (o_fatbits == 16 && v[2]) {
                    if (!strncasecmp_x(v + 2, "le", 3)) o_fatbe = 0;
                    else if (!strncasecmp_x(v + 2, "be", 3)) o_fatbe = 1;
                    else help();
                }
                break;
            case 'd': if (!*v && i + 1 < argc) v = argv[++i]; o_dir = v; break;
            case 'D': o_imgdir = 1; break;
            case 'e': if (!*v && i + 1 < argc) v = argv[++i]; errf = v; break;
            case 'i': if (!*v && i + 1 < argc) v = argv[++i]; imif = v; break;
            case 'k': o_skipbad = 1; break;
            case 'l': o_lower = 1; break;
            case 'L': o_lfn = 1; break;
            case 'q': o_quiet = 1; break;
            default: help();
            }
        } else if (!cmd) cmd = p;
        else if (!img) img = p;
        else if (o_npaths < 64) {
            char *q = strdup(p);
            size_t k;
            for (k = 0; q[k]; k++) if (q[k] == '\\') q[k] = '/';
            while (q[0] && q[strlen(q) - 1] == '/') q[strlen(q) - 1] = 0;
            o_paths[o_npaths++] = q;
        }
    }
    if (!cmd || !img) help();
    off_cmd = off >= 0;
    mode_get = !strcmp(cmd, "get");
    mode_list = !strcmp(cmd, "tree") || !strcmp(cmd, "ls");
    mode_check = !strcmp(cmd, "check");
    if (!mode_get && !mode_list && !mode_check && strcmp(cmd, "info")) help();
    if (mode_get && o_imgdir) {
        const char *b = img, *q, *e;
        for (q = img; *q; q++) if (*q == '/' || *q == '\\' || *q == ':') b = q + 1;
        e = strrchr(b, '.');
        if (!e || e == b) die("-D: the image name has no extension: %s", b);
        snprintf(imgdir, sizeof imgdir, "%s%s%.*s", o_dir, o_dir[0] ? "/" : "", (int)(e - b), b);
        o_dir = imgdir;
    }
    {
        uint8_t head[4];
        size_t hn = 0;
        FILE *hf = fopen(img, "rb");
        if (hf) { hn = fread(head, 1, 4, hf); fclose(hf); }
        is_zip = zip_is(img, head, hn);
    }
    if (imif) imi_read(imif);
    if (is_zip) zip_prepare(img, imif != NULL);
    else if (!imif && imi_exists(img, imipath, sizeof imipath)) imi_read(imipath);
    if (g_imi.have) {
        if (off < 0 && g_imi.offset > 0) off = g_imi.offset;
        if (!ssz && g_imi.sector_bytes) ssz = g_imi.sector_bytes;
        if (!errf && g_imi.imh[0] && !is_zip) { imi_relative(g_imi.imh, imhpath, sizeof imhpath); errf = imhpath; }
    }
    if (is_zip) img = zip_img_name;
    open_image(img, off, part, ssz);
    if (off_cmd && g_d88) die("-o: not for a D88 image");
    if (part > 0 && !nparts && !nhparts) die("-p: no partition table (MBR / X68K) in the image");
    imh_setup(img, errf);
    fat_load();
    if (!strcmp(cmd, "info")) {
        uint32_t i2;
        uint32_t nfs = 0;
        do_info(img);
        for (i2 = 0; i2 < spf; i2++) nfs += fat_bad[i2];
        if (nfs) printf("warning    : %u FAT sectors are error sectors in every copy\n", nfs);
        return 0;
    }
    {
        uint32_t rl = fat_bits == 32 ? clu_lba(root_clu) : root_lba;
        if (vol_flag(rl) == 2) die("the root directory (sector %u, %d bytes) is not in the image: cut, or an unknown layout", rl, bps);
    }
    if (mode_get && o_dir[0]) mkdirs(o_dir);
    walk(0, "", mode_get ? o_dir : "", 0);
    if (!o_quiet || n_bad)
        fprintf(stderr, "%u files, %u directories, %u damaged%s\n", n_files, n_dirs, n_bad, mode_get ? "" : "");
    if (fat_diff && !o_quiet) fprintf(stderr, "warning: %u FAT sectors differ between the FAT copies\n", fat_diff);
    return n_bad ? 2 : 0;
}
