/* basicImg2file - extract files from F-BASIC / N88-BASIC disk images. */
#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <stdint.h>
#include <stdarg.h>
#include <sys/types.h>
#include <sys/stat.h>
#ifdef _WIN32
#include <direct.h>
#define MKDIR(p)        _mkdir(p)
#else
#define MKDIR(p)        mkdir(p, 0777)
#endif

#define VERSION "0.10"
#define PROG_NAME "basicImg2file"

static int strncasecmp_x(char const* a, char const* b, size_t n);
#include "zipmem.h"
#include "sjisname.h"

#define SECSZ       256
#define TRACK_MAX   168
#define R_MAX       32
#define FILE_MAX    1024

#define SYS_AUTO    0
#define SYS_FBASIC  1
#define SYS_N88     2

#define FMT_AUTO    0
#define FMT_RAW     1
#define FMT_D88     2

#define D_SECTOR    1
#define D_MISSING   2
#define D_CHAIN     4
#define D_FAT       8
#define D_DIR       16
#define D_LOOP      32

#define T_ASCII     0
#define T_BASIC     1
#define T_MACHINE   2
#define T_DATA      3
#define T_RANDOM    4

typedef struct {
    uint32_t    off;
    uint16_t    len;
    uint8_t     here;
    uint8_t     bad;
} Sec;

typedef struct {
    char const* media;
    int         sys;
    int         heads;
    int         spt;
    int         spc;
    int         trk;
    int         fat1;
    int         nfat;
    int         dir1;
    int         dirn;
    int         base;
    int         nclu;
} Layout;

typedef struct {
    char        name[72];
    int         type;
    int         encoded;
    int         wprot;
    int         verify;
    int         first;
    int         dirbad;
} Entry;

typedef struct {
    int         flags;
    int         chain_at;
    int         nbad;
    int         first[4][3];
    int         nsec;
} FStat;

static uint8_t*     s_mem;
static size_t       s_size;
static int          s_d88;
static Sec          s_sec[TRACK_MAX][R_MAX + 1];
static int          s_ntrk;
static int          s_spt;
static char         s_imh_name[1024];
static uint32_t     s_imh_n, s_imh_nbad;

static Layout       s_lay;
static int          s_best;
static uint8_t      s_fat[SECSZ];
static int          s_fat_bad, s_fat_diff;

static Entry        s_ent[FILE_MAX];
static int          s_nent;
static uint8_t      s_buf[256 * R_MAX * SECSZ];

static char const*  s_dir = "";
static int          s_skipbad, s_lower, s_quiet, s_imgdir, s_whole, s_sjis;
static int          s_fmt, s_sys, s_opt_spc, s_opt_base = -1;
static char const*  s_paths[64];
static int          s_npaths;

static int strncasecmp_x(char const* a, char const* b, size_t n)
{
    size_t i;
    for (i = 0; i < n; i++) {
        int x = toupper((unsigned char)a[i]);
        int y = toupper((unsigned char)b[i]);
        if (x != y) return x - y;
        if (!x) break;
    }
    return 0;
}

static char const* base_name(char const* p)
{
    char const* b = p;
    for (; *p; p++)
        if (*p == '/' || *p == '\\' || *p == ':') b = p + 1;
    return b;
}

static int ext_eq(char const* name, char const* ext)
{
    char const* dot = strrchr(name, '.');
    return dot && strncasecmp_x(dot + 1, ext, strlen(ext) + 1) == 0;
}

static int d88_load(void)
{
    uint32_t total, t, first = 0;
    if (s_size < 0x2A0 + 16) return 0;
    total = le32(s_mem + 0x1C);
    if (total < 0x2A0 || total > s_size + 65536) return 0;
    for (t = 0; t < 160 && !first; t++) first = le32(s_mem + 0x20 + t * 4);
    if (first < 0x2A0 || first > 0x2B0 || first + 16 > s_size) return 0;
    if (s_mem[first + 3] > 7 || le16(s_mem + first + 4) > 64) return 0;
    for (t = 0; 0x20 + t * 4 < first && t < TRACK_MAX; t++) {
        uint32_t o = le32(s_mem + 0x20 + t * 4);
        uint32_t i, n = 1;
        if (!o || o + 16 > s_size) continue;
        for (i = 0; i < n && o + 16 <= s_size; i++) {
            uint8_t const* h = s_mem + o;
            uint32_t len = le16(h + 14);
            Sec* q = h[2] <= R_MAX ? &s_sec[t][h[2]] : NULL;
            int bad = h[8] != 0 && h[8] != 0x10;
            n = le16(h + 4);
            if (q && len && o + 16 + len <= s_size && (!q->here || (q->bad && !bad))) {
                q->off = o + 16;
                q->len = (uint16_t)(len > SECSZ ? SECSZ : len);
                q->here = 1;
                q->bad = (uint8_t)bad;
                if ((int)t >= s_ntrk) s_ntrk = (int)t + 1;
            }
            o += 16 + len;
        }
    }
    return s_ntrk > 0;
}

static void raw_load(void)
{
    uint32_t off = 0;
    int t, r;
    int mixed = s_size == 26u * 128 + 153u * 26 * 256;
    int spt = s_size >= 900000 ? 26 : 16;
    if (s_size > 1100000) die("not a 2D / 2DD / 2HD BASIC disk image (%lu bytes)", (unsigned long)s_size);
    for (t = 0; t < TRACK_MAX; t++) {
        for (r = 1; r <= spt; r++) {
            uint32_t len = mixed && !t ? 128 : SECSZ;
            if (off + len > s_size) return;
            s_sec[t][r].off = off;
            s_sec[t][r].len = (uint16_t)len;
            s_sec[t][r].here = 1;
            s_ntrk = t + 1;
            off += len;
        }
    }
}

static void spt_count(void)
{
    int t, r, n26 = 0, n16 = 0;
    for (t = 1; t < s_ntrk; t++) {
        for (r = R_MAX; r > 0 && !s_sec[t][r].here; r--)
            ;
        if (r > 20) n26++;
        else if (r) n16++;
    }
    s_spt = n26 > n16 ? 26 : 16;
}

static void imh_set(uint8_t const* text, size_t len, char const* name)
{
    size_t i;
    int t = 0, r = 0;
    snprintf(s_imh_name, sizeof s_imh_name, "%s", name);
    for (i = 0; i < len; i++) {
        int c = text[i];
        if (c != '.' && c != 'x' && c != 'X') continue;
        s_imh_n++;
        if (c != '.') s_imh_nbad++;
        while (t < s_ntrk) {
            if (++r > R_MAX) { r = 0; t++; }
            else if (s_sec[t][r].here) break;
        }
        if (t < s_ntrk && c != '.') s_sec[t][r].bad = 1;
    }
}

static int imh_find(char const* img, char* out, size_t outsz)
{
    static char const* const ext[] = { ".imh", ".IMH", ".Imh" };
    char const* dot = strrchr(base_name(img), '.');
    int len = (int)(dot ? (size_t)(dot - img) : strlen(img));
    int i;
    for (i = 0; i < 3; i++) {
        FILE* f;
        snprintf(out, outsz, "%.*s%s", len, img, ext[i]);
        f = fopen(out, "rb");
        if (f) { fclose(f); return 1; }
    }
    return 0;
}

static char const* zip_prepare(char const* path)
{
    int i, iimg = -1, iimh = -1;
    if (!zip_open(path)) die("%s: empty zip", path);
    for (i = 0; i < z_n; i++) {
        char const* b = base_name(z_ent[i].name);
        if (!*b) continue;
        if (ext_eq(b, "imh")) {
            if (iimh < 0) iimh = i;
        } else if (!ext_eq(b, "imi") && iimg < 0) {
            iimg = i;
        }
    }
    if (iimg < 0) die("%s: no image in the zip", path);
    if (iimh >= 0) z_imh = zip_get(&z_ent[iimh], &z_imh_len);
    s_mem = zip_get(&z_ent[iimg], &s_size);
    return base_name(z_ent[iimg].name);
}

static uint8_t const* sec_get(int t, int r, int* flag)
{
    static uint8_t s_short[SECSZ];
    Sec const* q;
    *flag = D_MISSING;
    if (t < 0 || t >= TRACK_MAX || r < 1 || r > R_MAX || !s_sec[t][r].here) return NULL;
    q = &s_sec[t][r];
    *flag = q->bad ? D_SECTOR : 0;
    if (q->len == SECSZ) return s_mem + q->off;
    memset(s_short, 0, sizeof s_short);
    memcpy(s_short, s_mem + q->off, q->len);
    return s_short;
}

static int fat_load(Layout const* l)
{
    int i, f, got = 0;
    s_fat_bad = s_fat_diff = 0;
    for (i = 0; i < l->nfat; i++) {
        uint8_t const* p = sec_get(l->trk, l->fat1 + i, &f);
        if (!p) continue;
        if (got == 2) {
            if (!f && memcmp(s_fat, p, SECSZ)) s_fat_diff++;
        } else if (!got || !f) {
            memcpy(s_fat, p, SECSZ);
            got = f ? 1 : 2;
        }
    }
    s_fat_bad = got != 2;
    return got;
}

static int fat_get(Layout const* l, int c)
{
    int i = c + (l->sys == SYS_FBASIC ? 5 : 0);
    return i < SECSZ ? s_fat[i] : 0xFF;
}

static int last_used(Layout const* l, int v)
{
    if (l->sys == SYS_FBASIC) return v == 0xFD ? 0 : v - 0xC0 + 1;
    return v - 0xC0;
}

static int fat_is_last(Layout const* l, int v)
{
    return v >= 0xC0 && v < 0xFE && last_used(l, v) <= l->spc;
}

static int chain_read(Layout const* l, int first, uint8_t* buf, size_t cap, FStat* st)
{
    uint8_t seen[256];
    int c = first, nsec = 0;
    memset(seen, 0, sizeof seen);
    memset(st, 0, sizeof *st);
    for (;;) {
        int v, n, i;
        if (c >= l->nclu) { st->flags |= D_CHAIN; st->chain_at = c; break; }
        if (seen[c]) { st->flags |= D_LOOP; break; }
        seen[c] = 1;
        v = fat_get(l, c);
        n = l->spc;
        if (v >= l->nclu) {
            if (!fat_is_last(l, v)) { st->flags |= D_CHAIN; st->chain_at = c; break; }
            n = last_used(l, v);
        }
        for (i = 0; i < n; i++) {
            int k = c * l->spc + i;
            int t = l->base + k / l->spt;
            int r = k % l->spt + 1;
            int f;
            uint8_t const* p = sec_get(t, r, &f);
            if (f) {
                st->flags |= f;
                if (st->nbad < 4) {
                    st->first[st->nbad][0] = t / l->heads;
                    st->first[st->nbad][1] = t % l->heads;
                    st->first[st->nbad][2] = r;
                }
                st->nbad++;
            }
            if ((size_t)(nsec + 1) * SECSZ > cap) break;
            if (p) memcpy(buf + (size_t)nsec * SECSZ, p, SECSZ);
            else memset(buf + (size_t)nsec * SECSZ, 0, SECSZ);
            nsec++;
        }
        if (v >= l->nclu) break;
        c = v;
    }
    st->nsec = nsec;
    return nsec;
}

static int word(Layout const* l, uint8_t const* p)
{
    return l->sys == SYS_FBASIC ? p[0] << 8 | p[1] : p[1] << 8 | p[0];
}

static long basic_by_length(Layout const* l, uint8_t const* b, long n, long p)
{
    while (p + 2 <= n) {
        int w = word(l, b + p);
        if (!w) return p + 2;
        if (w < 5) return -1;
        p += w;
    }
    return -1;
}

static long basic_by_link(Layout const* l, uint8_t const* b, long n, long p0)
{
    long z;
    if (p0 + 2 > n) return -1;
    for (z = p0 + 5; z <= p0 + 300 && z < n; z++) {
        int link = word(l, b + p0);
        long p = z;
        for (;;) {
            int w;
            if (p + 2 > n || b[p - 1]) break;
            w = word(l, b + p);
            if (!w) {
                if (p + 2 > n - SECSZ) return p + 2;
                break;
            }
            if (w <= link) break;
            p += w - link;
            link = w;
        }
    }
    return -1;
}

static long end_by_tail(uint8_t const* b, long n, int any)
{
    long p = n;
    uint8_t pad = b[n - 1];
    if (pad == 0 || pad == 0xFF)
        while (p > n - SECSZ && b[p - 1] == pad) p--;
    if (p <= n - SECSZ || b[p - 1] != 0x1A) return -1;
    p--;
    if (any) return p;
    return p >= 2 && !b[p - 1] && !b[p - 2] ? p : -1;
}

static long file_len(Layout const* l, Entry const* e, uint8_t const* b, long n, int* exact)
{
    long len = -1, p;
    *exact = 0;
    if (!n) { *exact = 1; return 0; }
    switch (e->type) {
    case T_MACHINE:
        if (l->sys == SYS_N88) {
            len = (long)word(l, b + 2) - word(l, b) + 4;
        } else {
            for (p = 0; p + 5 <= n && !b[p]; p += 5 + word(l, b + p + 1))
                ;
            if (p + 5 <= n && b[p] == 0xFF) len = p + 5;
        }
        break;
    case T_BASIC:
        if (!e->encoded) {
            p = l->sys == SYS_FBASIC ? 3 : b[0] == 0xFF ? 1 : 0;
            if (l->sys == SYS_N88) len = basic_by_length(l, b, n, p);
            if (len <= n - SECSZ) len = basic_by_link(l, b, n, p);
        }
        if (len <= n - SECSZ) len = end_by_tail(b, n, e->encoded);
        break;
    case T_ASCII:
        for (p = 0; p < n && b[p] && b[p] != 0x1A; p++)
            ;
        if (p < n && b[p] == 0x1A) len = p;
        if (len <= n - SECSZ && l->sys == SYS_FBASIC) len = end_by_tail(b, n, 1);
        break;
    default:
        break;
    }
    if (len > n - SECSZ && len <= n) { *exact = 1; return len; }
    return n;
}

static int is_lead(int c)  { return (c >= 0x81 && c <= 0x9F) || (c >= 0xE0 && c <= 0xFC); }
static int is_trail(int c) { return c >= 0x40 && c <= 0xFC && c != 0x7F; }

static void name_put(char* out, size_t sz, uint8_t const* s, int n)
{
    size_t k = strlen(out);
    int i;
    while (n > 0 && s[n - 1] == ' ') n--;
    for (i = 0; i < n && k + 4 < sz; i++) {
        int c = s[i];
        if (s_sjis && is_lead(c) && i + 1 < n && is_trail(s[i + 1])) {
            out[k++] = (char)c;
            out[k++] = (char)s[++i];
        } else if (c < 0x20 || (c >= 0x7F && c <= 0xA0) || c >= 0xE0 || strchr("\\/:*?\"<>|", c)) {
            k += (size_t)sprintf(out + k, "%%%02X", c);
        } else {
            out[k++] = (char)(s_lower && c < 0x80 ? tolower(c) : c);
        }
    }
    out[k] = 0;
}

static void name_fix(char* name, size_t sz)
{
    static char const* const dev[] = { "CON", "PRN", "AUX", "NUL" };
    char tmp[72];
    size_t i, n = strcspn(name, ".");
    int k, hit = !name[0];
    for (i = 0; i < 4; i++)
        if (n == 3 && !strncasecmp_x(name, dev[i], 3)) hit = 1;
    if (n == 4 && name[3] >= '1' && name[3] <= '9' && (!strncasecmp_x(name, "COM", 3) || !strncasecmp_x(name, "LPT", 3))) hit = 1;
    snprintf(tmp, sizeof tmp, "%s", name);
    n = strlen(tmp);
    if (n && tmp[n - 1] == '.') snprintf(tmp + n - 1, sizeof tmp - n + 1, "%%2E");
    snprintf(name, sz, "%s%.60s", hit ? "_" : "", tmp);
    n = strlen(name);
    for (k = 2; k < 1000; k++) {
        for (i = 0; i < (size_t)s_nent; i++)
            if (!strncasecmp_x(s_ent[i].name, name, sz)) break;
        if (i == (size_t)s_nent) return;
        snprintf(name + n, sz - n, "~%d", k);
    }
}

static int entry_ok(Layout const* l, uint8_t const* e)
{
    int i, n = l->sys == SYS_FBASIC ? 8 : 9;
    for (i = 0; i < n; i++)
        if (e[i] < 0x20 || e[i] == 0x7F) return 0;
    if (l->sys == SYS_N88) return (e[9] & 0x0E) == 0;
    return e[11] <= 2 && (e[12] == 0 || e[12] == 0xFF) && (e[13] == 0 || e[13] == 0xFF);
}

static void entry_set(Layout const* l, uint8_t const* e, Entry* en)
{
    char tmp[72];
    memset(en, 0, sizeof *en);
    if (l->sys == SYS_FBASIC) {
        name_put(en->name, sizeof en->name, e, 8);
        en->type = e[13] ? T_RANDOM : e[11] == 2 ? T_MACHINE : e[12] ? T_ASCII : e[11] == 1 ? T_DATA : T_BASIC;
        en->first = e[14];
    } else {
        name_put(en->name, sizeof en->name, e, 6);
        if (memcmp(e + 6, "   ", 3)) {
            strcat(en->name, ".");
            name_put(en->name, sizeof en->name, e + 6, 3);
        }
        en->type = e[9] & 0x01 ? T_MACHINE : e[9] & 0x80 ? T_BASIC : T_ASCII;
        en->wprot = (e[9] & 0x10) != 0;
        en->encoded = (e[9] & 0x20) != 0;
        en->verify = (e[9] & 0x40) != 0;
        en->first = e[10];
    }
    snprintf(tmp, sizeof tmp, "%s", en->name);
    sjis_host(tmp, en->name, sizeof en->name);
    name_fix(en->name, sizeof en->name);
}

static int dir_load(Layout const* l, int* nbad, int* missing)
{
    int esz = l->sys == SYS_FBASIC ? 32 : 16;
    int i, k, f;
    s_nent = *nbad = *missing = 0;
    for (i = l->dir1 - 1; i < l->dir1 - 1 + l->dirn; i++) {
        uint8_t const* p = sec_get(l->trk + i / l->spt, i % l->spt + 1, &f);
        if (f) ++*missing;
        if (!p) continue;
        for (k = 0; k < SECSZ; k += esz) {
            uint8_t const* e = p + k;
            if (e[0] == 0xFF && !f) return 1;
            if (e[0] == 0 || e[0] == 0xFF) continue;
            if (!entry_ok(l, e)) { ++*nbad; continue; }
            if (s_nent < FILE_MAX) {
                Entry en;
                entry_set(l, e, &en);
                en.dirbad = f;
                s_ent[s_nent++] = en;
            }
        }
    }
    return 0;
}

static int fat_plausible(Layout const* l)
{
    int c;
    if (l->sys == SYS_FBASIC && s_fat[0]) return 0;
    for (c = 0; c < l->nclu; c++) {
        int v = fat_get(l, c);
        if (v >= l->nclu && v < 0xFD && !fat_is_last(l, v)) return 0;
    }
    return 1;
}

static int layout_score(Layout const* l)
{
    int i, nbad, missing, ended, plausible, score = 0;
    if (!fat_load(l)) return -1;
    ended = dir_load(l, &nbad, &missing);
    plausible = fat_plausible(l);
    if (missing == l->dirn || nbad > s_nent) return -1;
    if (!s_nent && (!ended || !plausible)) return -1;
    if (l->sys == SYS_N88) {
        int own = (l->trk - l->base) * l->spt / l->spc;
        score += own < l->nclu && fat_get(l, own) == 0xFE ? 4 : -4;
    }
    if (plausible) score += 2;
    for (i = 0; i < s_nent; i++) {
        FStat st;
        int exact;
        long n = (long)chain_read(l, s_ent[i].first, s_buf, sizeof s_buf, &st) * SECSZ;
        if (st.flags & (D_CHAIN | D_LOOP)) { score -= 2; continue; }
        score++;
        file_len(l, &s_ent[i], s_buf, n, &exact);
        if (n && exact) score += 4;
    }
    return score - nbad * 2;
}

static void layout_try(Layout l, int bonus)
{
    int tracks = s_ntrk, sc;
    if (s_sys && s_sys != l.sys) return;
    if (s_opt_spc) l.spc = s_opt_spc;
    if (s_opt_base >= 0) l.base = s_opt_base;
    if (l.trk >= s_ntrk) return;
    if (l.spt == 16 && l.heads == 2 && tracks < 80) tracks = 80;
    l.nclu = (tracks - l.base) * l.spt / l.spc;
    if (l.nclu > (l.sys == SYS_FBASIC ? 152 : 160) && l.spt == 16 && l.spc == 8) l.nclu = l.sys == SYS_FBASIC ? 152 : 160;
    if (l.nclu > 0xC0) l.nclu = 0xC0;
    sc = layout_score(&l) + bonus;
    if (sc - bonus >= 0 && sc > s_best) { s_best = sc; s_lay = l; }
}

static void side_fold(void)
{
    int t, used = 0;
    if (!s_d88) return;
    for (t = 1; t < s_ntrk; t += 2) used |= s_sec[t][1].here;
    if (used) return;
    for (t = 0; t < TRACK_MAX; t++) {
        if (t * 2 < TRACK_MAX) memcpy(s_sec[t], s_sec[t * 2], sizeof s_sec[t]);
        else memset(s_sec[t], 0, sizeof s_sec[t]);
    }
    s_ntrk = (s_ntrk + 1) / 2;
}

static void layout_find(void)
{
    static Layout const f2d   = { "2D",  SYS_FBASIC, 2, 16,  8,  2,  1, 1, 4, 29, 4, 0 };
    static Layout const f2dd  = { "2DD", SYS_FBASIC, 2, 16, 16,  2,  1, 1, 4, 29, 4, 0 };
    static Layout const f2hd  = { "2HD", SYS_FBASIC, 2, 26, 26,  1,  1, 1, 4, 23, 2, 0 };
    static Layout const n1d   = { "1D",  SYS_N88,    1, 16,  8, 18, 14, 3, 1, 12, 0, 0 };
    static Layout const n2d   = { "2D",  SYS_N88,    2, 16,  8, 37, 14, 3, 1, 12, 0, 0 };
    static Layout const n2dd  = { "2DD", SYS_N88,    2, 16, 16, 80, 14, 3, 1, 12, 0, 0 };
    static Layout const n2hd  = { "2HD", SYS_N88,    2, 26, 26, 70, 24, 3, 1, 22, 0, 0 };
    Layout l;
    int dd = s_ntrk > 88;
    s_best = -1;
    side_fold();
    if (s_spt == 26) {
        layout_try(f2hd, 0);
        layout_try(n2hd, 0);
    } else {
        layout_try(f2d, dd ? 0 : 3);
        layout_try(n2d, dd ? 0 : 3);
        if (dd) {
            layout_try(f2dd, 3);
            for (l = f2dd; l.base > 0; ) {
                l.base -= 2;
                layout_try(l, 0);
            }
            layout_try(n2dd, 3);
        } else {
            layout_try(n1d, 0);
        }
    }
    if (s_best < 0 && s_sys != SYS_FBASIC) {
        int f;
        l = s_spt == 26 ? n2hd : dd ? n2dd : n2d;
        for (l.trk = 2; l.trk < s_ntrk; l.trk++) {
            uint8_t const* a = sec_get(l.trk, l.fat1, &f);
            uint8_t const* b = sec_get(l.trk, l.fat1 + 1, &f);
            uint8_t const* c = sec_get(l.trk, l.fat1 + 2, &f);
            if (a && b && c && !memcmp(a, b, SECSZ) && !memcmp(a, c, SECSZ)) layout_try(l, 0);
        }
    }
    if (s_best < 0)
        die("no F-BASIC / N88-BASIC directory in the image");
}

static int path_wanted(char const* p)
{
    int i;
    if (!s_npaths) return 1;
    for (i = 0; i < s_npaths; i++)
        if (!strncasecmp_x(p, s_paths[i], 1024)) return 1;
    return 0;
}

static void mkdirs(char const* path)
{
    char tmp[2048];
    size_t i;
    snprintf(tmp, sizeof tmp, "%s", path);
    for (i = 1; tmp[i]; i++) {
        if (tmp[i] == '/' || tmp[i] == '\\') {
            char ch = tmp[i];
            tmp[i] = 0;
            MKDIR(tmp);
            tmp[i] = ch;
        }
    }
    MKDIR(tmp);
}

static void add_text(char* out, size_t sz, char const* fmt, ...)
{
    size_t n = strlen(out);
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(out + n, sz - n, fmt, ap);
    va_end(ap);
}

static void damage_text(FStat const* st, char* out, size_t sz)
{
    int i;
    out[0] = 0;
    if (st->flags & D_SECTOR) add_text(out, sz, ", error sector");
    if (st->flags & D_MISSING) add_text(out, sz, ", missing sector");
    if (st->flags & D_CHAIN) add_text(out, sz, ", broken chain (cluster %d)", st->chain_at);
    if (st->flags & D_LOOP) add_text(out, sz, ", chain loop");
    if (st->flags & D_FAT) add_text(out, sz, ", FAT error");
    if (st->flags & D_DIR) add_text(out, sz, ", directory error");
    if (out[0]) memmove(out, out + 2, strlen(out + 2) + 1);
    if (!st->nbad) return;
    add_text(out, sz, " [%d sectors:", st->nbad);
    for (i = 0; i < st->nbad && i < 4; i++)
        add_text(out, sz, " C%d H%d R%d", st->first[i][0], st->first[i][1], st->first[i][2]);
    add_text(out, sz, st->nbad > 4 ? " ...]" : "]");
}

static int file_write(char const* full, uint8_t const* b, size_t len)
{
    FILE* o = fopen(full, "wb");
    int ok;
    if (!o) { fprintf(stderr, "can't write: %s\n", full); return 0; }
    ok = fwrite(b, 1, len, o) == len;
    if (fclose(o)) ok = 0;
    if (!ok) fprintf(stderr, "write error: %s\n", full);
    return ok;
}

static int files_do(int get, int list)
{
    static char const* const tname[] = { "ASCII", "BASIC", "machine", "data", "random" };
    int i, nbad, missing, nfile = 0, ndam = 0, nerr = 0;
    dir_load(&s_lay, &nbad, &missing);
    for (i = 0; i < s_nent; i++) {
        Entry const* e = &s_ent[i];
        FStat st;
        char dt[512], full[2048];
        long n, len;
        int exact;
        if (!path_wanted(e->name)) continue;
        nfile++;
        n = (long)chain_read(&s_lay, e->first, s_buf, sizeof s_buf, &st) * SECSZ;
        len = file_len(&s_lay, e, s_buf, n, &exact);
        if (s_whole) { len = n; exact = 0; }
        if (e->dirbad) st.flags |= D_DIR;
        if (s_fat_bad) st.flags |= D_FAT;
        damage_text(&st, dt, sizeof dt);
        if (st.flags) ndam++;
        if (list) {
            printf("%-14s %8ld%c %s%s%s%s", e->name, len, exact ? ' ' : '*', tname[e->type],
                   e->wprot ? " protected" : "", e->encoded ? " encoded" : "", e->verify ? " verify" : "");
            if (st.flags) printf("  [DAMAGED: %s]", dt);
            printf("\n");
        } else if (st.flags && !s_quiet) {
            fprintf(stderr, "damaged: %s  %s\n", e->name, dt);
        }
        if (!get) continue;
        if (st.flags && s_skipbad) { fprintf(stderr, "skipped: %s\n", e->name); continue; }
        snprintf(full, sizeof full, "%.1900s%s%.80s", s_dir, s_dir[0] ? "/" : "", e->name);
        if (!file_write(full, s_buf, (size_t)len)) nerr++;
        else if (!s_quiet) printf("%s%s\n", full, st.flags ? "  (DAMAGED)" : "");
    }
    if (missing) fprintf(stderr, "warning: %d directory sectors are missing or error sectors\n", missing);
    if (nbad) fprintf(stderr, "warning: %d broken directory entries\n", nbad);
    if (s_fat_diff && !s_quiet) fprintf(stderr, "warning: the FAT copies differ\n");
    if (!s_quiet || ndam) fprintf(stderr, "%d files, %d damaged\n", nfile, ndam);
    if (s_npaths && !nfile) die("no such file in the image");
    if (nerr) return 1;
    return ndam || missing || nbad ? 2 : 0;
}

static void do_info(char const* img)
{
    Layout const* l = &s_lay;
    int c, t, r, f, nfree = 0, nres = 0, nsec = 0, nerr = 0;
    uint8_t const* id;
    for (t = 0; t < s_ntrk; t++) {
        for (r = 1; r <= R_MAX; r++) {
            nsec += s_sec[t][r].here;
            nerr += s_sec[t][r].bad;
        }
    }
    for (c = 0; c < l->nclu; c++) {
        nfree += fat_get(l, c) == 0xFF;
        nres += fat_get(l, c) == 0xFE;
    }
    printf("image      : %s (%lu bytes)%s\n", img, (unsigned long)s_size, s_d88 ? "  D88/D77 container" : "");
    printf("system     : %s %s\n", l->sys == SYS_FBASIC ? "F-BASIC" : "N88-BASIC", l->media);
    printf("geometry   : %d tracks (%d heads), %d sectors/track\n", s_ntrk, l->heads, l->spt);
    printf("directory  : C%d H%d R%d, %d sectors, %d files\n", l->trk / l->heads, l->trk % l->heads, l->dir1, l->dirn, s_nent);
    printf("FAT        : C%d H%d R%d, %d %s\n", l->trk / l->heads, l->trk % l->heads, l->fat1, l->nfat, l->nfat > 1 ? "copies" : "copy");
    printf("clusters   : %d of %d sectors from C%d H%d, %d free, %d reserved\n",
           l->nclu, l->spc, l->base / l->heads, l->base % l->heads, nfree, nres);
    id = l->sys == SYS_FBASIC ? sec_get(0, 3, &f) : sec_get(l->trk, l->fat1 - 1, &f);
    if (id) {
        printf("ID         :");
        for (c = 0; c < 8; c++) printf(" %02X", id[c]);
        if (l->sys == SYS_N88) {
            for (c = 2; c < SECSZ && id[c] >= 0x20 && id[c] != 0xFF; c++)
                ;
            while (c > 2 && id[c - 1] == ' ') c--;
            if (c > 2) printf("  %.*s", c - 2, (char const*)id + 2);
        }
        printf("\n");
    }
    if (s_imh_name[0]) printf("error info : %s: %u sectors, %u error sectors\n", s_imh_name, s_imh_n, s_imh_nbad);
    printf("sectors    : %d, %d error sectors\n", nsec, nerr);
}

static void help(void)
{
    fputs("basicImg2file v" VERSION "  F-BASIC / N88-BASIC disk image -> files,\n"
          "                     with a damage check.  " __DATE__ "\n"
          "\n"
          "Usage> basicImg2file command [option] image [file ...]\n"
          "  command: tree | ls   list the files\n"
          "           get         write the files to a directory\n"
          "           check       only check (exit 2: damaged)\n"
          "           info        the layout, the ID, the error info\n"
          "  image:   raw image, D88 / D77 / D68, or a zip with an image\n"
          "           F-BASIC 2D / 2DD / 2HD (FM-8, FM-7, FM77AV, FM-11)\n"
          "           N88-BASIC 1D / 2D / 2DD / 2HD (PC-8801, PC-9801)\n"
          "  option:  -xSYS   the system: auto | fbasic | n88 (default auto)\n"
          "           -fFMT   the image format: auto | raw | d88 (default auto)\n"
          "           -c#     sectors per cluster (default: detected)\n"
          "           -t#     track of cluster 0, cylinder * 2 + side\n"
          "                   (default: detected)\n"
          "           -dDIR   output directory (get)\n"
          "           -D      get: write into a directory named after the image\n"
          "                   (IMAGE.d77 -> IMAGE; in DIR of -d, or in the current one)\n"
          "           -eIMH   the error sector information file (.imh);\n"
          "                   default: IMAGE.imh if it exists\n"
          "           -w      whole sectors: do not cut a file at its real end\n"
          "           -s      get: do not write the damaged files\n"
          "           -l      lower case file names\n"
          "           -k      names in Shift-JIS (default: one byte characters,\n"
          "                   kana $A1-$DF, other codes from $80 as %XX)\n"
          "           -q      quiet\n"
          "  file:   files of the image to get (default: all)\n"
          "  list:   '*' after a size: whole sectors, the real end is unknown\n"
          "  exit status: 0 ok, 1 error, 2 damaged files found\n", stderr);
    exit(1);
}

int main(int argc, char* argv[])
{
    char const* cmd = NULL;
    char const* img = NULL;
    char const* errf = NULL;
    char name[1024], imgdir[1024];
    uint8_t head[4] = { 0 };
    int i, get, list, nbad, missing;
    size_t hn;
    FILE* f;
    for (i = 1; i < argc; i++) {
        char const* p = argv[i];
        char const* v = p + 2;
        if (p[0] != '-' || !p[1]) {
            if (!cmd) cmd = p;
            else if (!img) img = p;
            else if (s_npaths < 64) s_paths[s_npaths++] = p;
            else die("too many files on the command line");
            continue;
        }
        if (strchr("xfctde", p[1])) {
            if (!*v && i + 1 < argc) v = argv[++i];
            if (!*v) help();
        } else if (*v) {
            help();
        }
        switch (p[1]) {
        case 'x':
            if (!strncasecmp_x(v, "auto", 5)) s_sys = SYS_AUTO;
            else if (!strncasecmp_x(v, "fbasic", 7)) s_sys = SYS_FBASIC;
            else if (!strncasecmp_x(v, "n88", 4)) s_sys = SYS_N88;
            else help();
            break;
        case 'f':
            if (!strncasecmp_x(v, "auto", 5)) s_fmt = FMT_AUTO;
            else if (!strncasecmp_x(v, "raw", 4)) s_fmt = FMT_RAW;
            else if (!strncasecmp_x(v, "d88", 4) || !strncasecmp_x(v, "d77", 4)) s_fmt = FMT_D88;
            else help();
            break;
        case 'c':
            s_opt_spc = (int)strtol(v, 0, 0);
            if (s_opt_spc < 1 || s_opt_spc > R_MAX) help();
            break;
        case 't':
            s_opt_base = (int)strtol(v, 0, 0);
            if (s_opt_base < 0 || s_opt_base > 16) help();
            break;
        case 'd': s_dir = v; break;
        case 'D': s_imgdir = 1; break;
        case 'e': errf = v; break;
        case 'w': s_whole = 1; break;
        case 's': s_skipbad = 1; break;
        case 'l': s_lower = 1; break;
        case 'k': s_sjis = 1; break;
        case 'q': s_quiet = 1; break;
        default: help();
        }
    }
    if (!cmd || !img) help();
    get = !strcmp(cmd, "get");
    list = !strcmp(cmd, "tree") || !strcmp(cmd, "ls");
    if (!get && !list && strcmp(cmd, "check") && strcmp(cmd, "info")) help();
    if (get && s_imgdir) {
        char const* b = base_name(img);
        char const* e = strrchr(b, '.');
        if (!e || e == b) die("-D: the image name has no extension: %s", b);
        snprintf(imgdir, sizeof imgdir, "%.500s%s%.*s", s_dir, s_dir[0] ? "/" : "", (int)(e - b), b);
        s_dir = imgdir;
    }
    f = fopen(img, "rb");
    if (!f) die("can't open: %s", img);
    hn = fread(head, 1, 4, f);
    fclose(f);
    if (zip_is(img, head, hn)) {
        img = zip_prepare(img);
    } else {
        s_mem = slurp(img, &s_size);
        if (!s_mem) die("can't read: %s", img);
        if (!errf && imh_find(img, name, sizeof name)) errf = name;
    }
    s_d88 = s_fmt != FMT_RAW && d88_load();
    if (!s_d88) {
        if (s_fmt == FMT_D88) die("not a D88 image: %s", img);
        raw_load();
    }
    spt_count();
    if (errf) {
        size_t len;
        uint8_t* t = slurp(errf, &len);
        if (!t) die("can't open the error sector information: %s", errf);
        imh_set(t, len, errf);
        free(t);
    } else if (z_imh) {
        imh_set(z_imh, z_imh_len, "(in the zip)");
    }
    layout_find();
    fat_load(&s_lay);
    if (!strcmp(cmd, "info")) {
        dir_load(&s_lay, &nbad, &missing);
        do_info(img);
        return 0;
    }
    if (get && s_dir[0]) mkdirs(s_dir);
    return files_do(get, list);
}
