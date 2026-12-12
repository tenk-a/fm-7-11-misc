/* mkkkdic.c: pubdic+ (EUC-JP) -> KKDIC.DIC for kkfep */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "kkdic.h"

#define MAXY    15
#define MAXT    40

typedef struct Ent {
    unsigned char   y[MAXY];
    unsigned char   ny;
    unsigned char   wc;
    unsigned char   fq;
    unsigned short  pr;
    unsigned char   nt;
    unsigned char   t[MAXT];
    long            rk;
} Ent;

static Ent* s_ent;
static long s_nent;
static long s_cap;
static int  s_level = 1;
static long s_skip_y;
static long s_skip_t;

static int pos_class(char const* p)
{
    static struct { char const* n; int wc; } const tab[] = {
        { "K5", WC_K5 }, { "G5", WC_G5 }, { "S5", WC_S5 }, { "T5", WC_T5 }, { "N5", WC_N5 },
        { "B5", WC_B5 }, { "M5", WC_M5 }, { "R5", WC_R5 }, { "W5", WC_W5 }, { "U5", WC_U5 },
        { "L5", WC_L5 }, { "C5", WC_C5 }, { "KS", WC_KS }, { "SX", WC_SX }, { "ZX", WC_ZX },
        { "KY", WC_KY }, { "KYmi", WC_KY }, { "KYme", WC_KY }, { "KYmime", WC_KY }, { "D2KY", WC_KY },
        { "aru", WC_R5 }, { 0, 0 }
    };
    char b[16];
    size_t n;
    int i;
    if (*p == '#')
        ++p;
    n = strlen(p);
    if (n == 0 || n >= sizeof b)
        return WC_N;
    strcpy(b, p);
    for (i = 0; tab[i].n; ++i) {
        if (strcmp(b, tab[i].n) == 0)
            return tab[i].wc;
    }
    if (b[n - 1] == 'r') {
        b[n - 1] = 0;
        for (i = 0; tab[i].n; ++i) {
            if (strcmp(b, tab[i].n) == 0)
                return tab[i].wc;
        }
    }
    return WC_N;
}

static int fq_bucket(int f)
{
    int b = 0;
    while (f > 0 && b < 7) {
        f >>= 1;
        ++b;
    }
    return b;
}

static int conv_yomi(unsigned char const* s, unsigned char* y)
{
    int n = 0;
    while (*s) {
        unsigned int j;
        if (s[0] < 0xA1 || s[1] < 0xA1)
            return -1;
        j = ((unsigned int)(s[0] & 0x7F) << 8) | (s[1] & 0x7F);
        s += 2;
        if (n >= MAXY)
            return -1;
        if (j >= 0x2421 && j <= 0x2473) {
            if (j == 0x2426 && s[0] == 0xA1 && s[1] == 0xAB) {
                y[n++] = K_VU;
                s += 2;
            } else {
                y[n++] = (unsigned char)(j - 0x2420);
            }
        } else if (j == 0x213C) {
            y[n++] = K_CHO;
        } else {
            return -1;
        }
    }
    return n;
}

static int conv_text(unsigned char const* s, unsigned char* t)
{
    int n = 0;
    int kr = -1;
    while (*s) {
        unsigned int j;
        int kata = 0;
        int k = 0;
        if (s[0] < 0x80) {
            if (s[0] < 0x20 || s[0] > 0x7E)
                return -1;
            j = kk_sjis_jis(g_fwascii[s[0] - 0x20]);
            s += 1;
        } else {
            if (s[0] < 0xA1 || s[1] < 0xA1)
                return -1;
            j = ((unsigned int)(s[0] & 0x7F) << 8) | (s[1] & 0x7F);
            s += 2;
        }
        if (j >= 0x2521 && j <= 0x2573) {
            kata = 1;
            k = (int)(j - 0x2520);
        } else if (j == 0x2574) {
            kata = 1;
            k = K_VU;
        } else if (j == 0x213C && kr >= 0) {
            kata = 1;
            k = K_CHO;
        }
        if (kata) {
            if (kr < 0 || t[kr] == 255) {
                if (n + 3 > MAXT)
                    return -1;
                t[n++] = KT_KATA;
                kr = n;
                t[n++] = 0;
            }
            if (n + 1 > MAXT)
                return -1;
            t[n++] = (unsigned char)k;
            ++t[kr];
            continue;
        }
        kr = -1;
        if (j >= 0x2421 && j <= 0x2473) {
            if (n + 1 > MAXT)
                return -1;
            t[n++] = (unsigned char)(j - 0x2420);
        } else if (j == 0x213C) {
            if (n + 1 > MAXT)
                return -1;
            t[n++] = K_CHO;
        } else {
            unsigned int c;
            int lv = kk_jis_level(j);
            if (lv < 0 || lv > s_level)
                return -2;
            c = kk_jis_sjis(j);
            if (n + 2 > MAXT)
                return -1;
            t[n++] = (unsigned char)(c >> 8);
            t[n++] = (unsigned char)c;
        }
    }
    return n;
}

static void add_line(char* line)
{
    char* f[5];
    int nf = 0;
    char* p = line;
    Ent e;
    int n;
    long fq;
    while (nf < 5) {
        while (*p == ' ' || *p == '\t')
            ++p;
        if (*p == 0 || *p == '\n' || *p == '\r')
            break;
        f[nf++] = p;
        while (*p && *p != ' ' && *p != '\t' && *p != '\n' && *p != '\r')
            ++p;
        if (*p)
            *p++ = 0;
    }
    if (nf < 4)
        return;
    memset(&e, 0, sizeof e);
    n = conv_yomi((unsigned char*)f[0], e.y);
    if (n <= 0) {
        ++s_skip_y;
        return;
    }
    e.ny = (unsigned char)n;
    n = conv_text((unsigned char*)f[1], e.t);
    if (n <= 0) {
        ++s_skip_t;
        return;
    }
    e.nt = (unsigned char)n;
    e.wc = (unsigned char)pos_class(f[2]);
    fq = strtol(f[3], 0, 10);
    e.fq = (unsigned char)(fq < 0 ? 0 : fq > 255 ? 255 : fq);
    e.pr = (unsigned short)(e.fq + 2);
    if (e.fq == 0 && strcmp(f[2], "#JNM") == 0)
        e.pr = 0;
    else if (e.fq == 0 && strcmp(f[2], "#JNS") == 0)
        e.pr = 1;
    if (e.fq == 0 && (strcmp(f[2], "#CN") == 0 || strcmp(f[2], "#JCN") == 0 || strcmp(f[2], "#CNS") == 0))
        e.fq = 32;
    if (e.fq == 0 && strcmp(f[2], "#JNS") == 0)
        e.fq = 4;
    if (s_nent >= s_cap) {
        s_cap = s_cap ? s_cap * 2 : 4096;
        s_ent = (Ent*)realloc(s_ent, (size_t)s_cap * sizeof(Ent));
        if (!s_ent) {
            fprintf(stderr, "mkkkdic: out of memory\n");
            exit(1);
        }
    }
    s_ent[s_nent++] = e;
}

static void add_tline(char* line)
{
    char* f[128];
    int nf = 0;
    char* p = line;
    char const* pos = 0;
    char const* fq = "0";
    char buf[1024];
    int i;
    if ((unsigned char)*p < 0x80)
        return;
    while (nf < 128) {
        while (*p == ' ' || *p == '\t')
            ++p;
        if (*p == 0 || *p == '\n' || *p == '\r')
            break;
        f[nf++] = p;
        while (*p && *p != ' ' && *p != '\t' && *p != '\n' && *p != '\r')
            ++p;
        if (*p)
            *p++ = 0;
    }
    for (i = 1; i < nf; ++i) {
        if (f[i][0] == '#') {
            char* s = strchr(f[i], '*');
            pos = f[i];
            fq = "0";
            if (s) {
                *s = 0;
                fq = s + 1;
            }
        } else if (pos && strlen(f[0]) + strlen(f[i]) + strlen(pos) + strlen(fq) + 8 < sizeof buf) {
            sprintf(buf, "%s %s %s %s\n", f[0], f[i], pos, fq);
            add_line(buf);
        }
    }
}

static int is_tdic(char const* name)
{
    size_t n = strlen(name);
    return n >= 2 && strcmp(name + n - 2, ".t") == 0;
}

static int ycmp(unsigned char const* a, int na, unsigned char const* b, int nb)
{
    int n = na < nb ? na : nb;
    int c = memcmp(a, b, (size_t)n);
    if (c)
        return c;
    return na - nb;
}

static int ent_cmp(void const* pa, void const* pb)
{
    Ent const* a = (Ent const*)pa;
    Ent const* b = (Ent const*)pb;
    int c = ycmp(a->y, a->ny, b->y, b->ny);
    if (c)
        return c;
    if (a->fq != b->fq)
        return (int)b->fq - (int)a->fq;
    if (a->wc != b->wc)
        return (int)a->wc - (int)b->wc;
    c = ycmp(a->t, a->nt, b->t, b->nt);
    if (c)
        return c;
    return a->rk < b->rk ? -1 : a->rk > b->rk;
}

static void dedup(void)
{
    long i;
    long o = 0;
    for (i = 0; i < s_nent; ++i) {
        long k;
        int dup = 0;
        for (k = o - 1; k >= 0; --k) {
            Ent* q = &s_ent[k];
            if (ycmp(q->y, q->ny, s_ent[i].y, s_ent[i].ny) != 0)
                break;
            if (q->wc == s_ent[i].wc && ycmp(q->t, q->nt, s_ent[i].t, s_ent[i].nt) == 0) {
                dup = 1;
                break;
            }
        }
        if (!dup)
            s_ent[o++] = s_ent[i];
    }
    s_nent = o;
}

static int rk_cmp(void const* pa, void const* pb)
{
    Ent const* a = *(Ent const* const*)pa;
    Ent const* b = *(Ent const* const*)pb;
    if (a->pr != b->pr)
        return (int)a->pr - (int)b->pr;
    if (a->ny != b->ny)
        return (int)b->ny - (int)a->ny;
    if (a->nt != b->nt)
        return (int)b->nt - (int)a->nt;
    return a < b ? 1 : a > b ? -1 : 0;
}

static void rank(void)
{
    Ent** p = (Ent**)malloc((size_t)s_nent * sizeof(Ent*));
    long i;
    if (!p) {
        fprintf(stderr, "mkkkdic: out of memory\n");
        exit(1);
    }
    for (i = 0; i < s_nent; ++i)
        p[i] = &s_ent[i];
    qsort(p, (size_t)s_nent, sizeof(Ent*), rk_cmp);
    for (i = 0; i < s_nent; ++i)
        p[i]->rk = i;
    free(p);
}

static unsigned char* s_img;
static long s_imgsz;
static int  s_nblk;
static long s_nread;
static long s_ncand;

static long pack(int minfq, long minrk, int write)
{
    long i = 0;
    int blk = 0;
    unsigned char cur[KKD_BLK];
    unsigned char prev[MAXY];
    int nprev = 0;
    int pos = 0;
    long dataoff;
    long total;
    s_nread = 0;
    s_ncand = 0;
    if (write)
        memset(s_img, 0, (size_t)s_imgsz);
    memset(cur, 0, sizeof cur);
    while (i < s_nent) {
        long j = i;
        unsigned char rec[KKD_BLK];
        int rn = 0;
        int nc = 0;
        int ncpos;
        int pre = 0;
        while (j < s_nent && ycmp(s_ent[j].y, s_ent[j].ny, s_ent[i].y, s_ent[i].ny) == 0)
            ++j;
        rec[rn++] = 0;
        for (; rn - 1 < s_ent[i].ny; ++rn)
            rec[rn] = s_ent[i].y[rn - 1];
        ncpos = rn++;
        {
            long k;
            for (k = i; k < j; ++k) {
                Ent* e = &s_ent[k];
                if (e->pr < minfq || e->rk < minrk)
                    continue;
                int same = e->nt == e->ny && memcmp(e->t, e->y, e->ny) == 0;
                int h = (e->wc != WC_N ? 0x80 : 0) | (fq_bucket(e->fq) << 4);
                if (rn + 3 + e->nt > KKD_BLK - 1 - 16 || nc >= 255)
                    break;
                if (!same && e->nt <= 15) {
                    rec[rn++] = (unsigned char)(h | e->nt);
                } else {
                    rec[rn++] = (unsigned char)h;
                    rec[rn++] = (unsigned char)(same ? 0 : e->nt);
                }
                if (e->wc != WC_N)
                    rec[rn++] = e->wc;
                if (!same) {
                    memcpy(rec + rn, e->t, e->nt);
                    rn += e->nt;
                }
                ++nc;
            }
        }
        rec[ncpos] = (unsigned char)nc;
        if (nc == 0) {
            i = j;
            continue;
        }
        if (pos > 0) {
            while (pre < nprev && pre < s_ent[i].ny && pre < 15 && prev[pre] == s_ent[i].y[pre])
                ++pre;
        }
        if (pos + rn - pre + 1 > KKD_BLK) {
            ++blk;
            pos = 0;
            pre = 0;
            memset(cur, 0, sizeof cur);
        }
        if (pos == 0 && write) {
            unsigned char* key = s_img + KKD_HDR + (long)blk * KKD_KEY;
            int k;
            for (k = 0; k < KKD_KEY; ++k)
                key[k] = (unsigned char)(k < s_ent[i].ny ? s_ent[i].y[k] : 0);
        }
        cur[pos] = (unsigned char)((pre << 4) | (s_ent[i].ny - pre));
        memcpy(cur + pos + 1, rec + 1 + pre, (size_t)(rn - 1 - pre));
        pos += rn - pre;
        memcpy(prev, s_ent[i].y, s_ent[i].ny);
        nprev = s_ent[i].ny;
        ++s_nread;
        s_ncand += nc;
        if (write) {
            dataoff = ((KKD_HDR + (long)s_nblk * KKD_KEY + KKD_BLK - 1) / KKD_BLK) * KKD_BLK;
            memcpy(s_img + dataoff + (long)blk * KKD_BLK, cur, KKD_BLK);
        }
        i = j;
    }
    if (pos > 0)
        ++blk;
    if (!write)
        s_nblk = blk;
    dataoff = ((KKD_HDR + (long)blk * KKD_KEY + KKD_BLK - 1) / KKD_BLK) * KKD_BLK;
    total = dataoff + (long)blk * KKD_BLK;
    return total;
}

static int  s_tkk;
static int  s_nidx;

static long pack_tkk(int minfq, long minrk, int write)
{
    long i = 0;
    int blk = 0;
    unsigned char cur[TKD_SEC];
    unsigned char prev[MAXY];
    int nprev = 0;
    int pos = 0;
    int nidx;
    s_nread = 0;
    s_ncand = 0;
    if (write)
        memset(s_img, 0, (size_t)s_imgsz);
    memset(cur, 0, sizeof cur);
    while (i < s_nent) {
        long j = i;
        unsigned char rec[TKD_SEC];
        int rn = 0;
        int nc = 0;
        int ncpos;
        int pre = 0;
        long k;
        while (j < s_nent && ycmp(s_ent[j].y, s_ent[j].ny, s_ent[i].y, s_ent[i].ny) == 0)
            ++j;
        rec[rn++] = 0;
        for (; rn - 1 < s_ent[i].ny; ++rn)
            rec[rn] = s_ent[i].y[rn - 1];
        ncpos = rn++;
        for (k = i; k < j; ++k) {
            Ent* e = &s_ent[k];
            int same = e->nt == e->ny && memcmp(e->t, e->y, e->ny) == 0;
            int n = same ? 0 : e->nt;
            long q;
            int dup = 0;
            if (e->pr < minfq || e->rk < minrk)
                continue;
            for (q = i; q < k && !dup; ++q) {
                Ent* o = &s_ent[q];
                dup = o->pr >= minfq && o->rk >= minrk && ycmp(o->t, o->nt, e->t, e->nt) == 0;
            }
            if (dup)
                continue;
            if (rn + 1 + n > TKD_SEC - 1 || nc >= 255)
                break;
            rec[rn++] = (unsigned char)n;
            memcpy(rec + rn, e->t, (size_t)n);
            rn += n;
            ++nc;
        }
        rec[ncpos] = (unsigned char)nc;
        if (nc == 0) {
            i = j;
            continue;
        }
        if (pos > 0) {
            while (pre < nprev && pre < s_ent[i].ny && pre < 15 && prev[pre] == s_ent[i].y[pre])
                ++pre;
        }
        if (pos + rn - pre + 1 > TKD_SEC) {
            ++blk;
            pos = 0;
            pre = 0;
            memset(cur, 0, sizeof cur);
        }
        if (pos == 0 && write) {
            unsigned char* key = s_img + TKD_SEC + (long)blk * TKD_KEY;
            for (k = 0; k < TKD_KEY; ++k)
                key[k] = (unsigned char)(k < s_ent[i].ny ? s_ent[i].y[k] : 0);
        }
        cur[pos] = (unsigned char)((pre << 4) | (s_ent[i].ny - pre));
        memcpy(cur + pos + 1, rec + 1 + pre, (size_t)(rn - 1 - pre));
        pos += rn - pre;
        memcpy(prev, s_ent[i].y, s_ent[i].ny);
        nprev = s_ent[i].ny;
        ++s_nread;
        s_ncand += nc;
        if (write)
            memcpy(s_img + (long)(1 + s_nidx + blk) * TKD_SEC, cur, TKD_SEC);
        i = j;
    }
    if (pos > 0)
        ++blk;
    nidx = (blk + TKD_NKEY - 1) / TKD_NKEY;
    if (!write) {
        s_nblk = blk;
        s_nidx = nidx;
    }
    return (long)(1 + nidx + blk) * TKD_SEC;
}

static long pack_any(int minfq, long minrk, int write)
{
    return s_tkk ? pack_tkk(minfq, minrk, write) : pack(minfq, minrk, write);
}

static void put16(unsigned char* p, long v)
{
    p[0] = (unsigned char)v;
    p[1] = (unsigned char)(v >> 8);
}

static void put16be(unsigned char* p, long v)
{
    p[0] = (unsigned char)(v >> 8);
    p[1] = (unsigned char)v;
}

static void usage(void)
{
    fprintf(stderr,
        "usage: mkkkdic [-t] [-2] [-f MINFQ] [-m MAXBYTES] -o OUT.DIC FILE.p|FILE.t...\n"
        "  FILE.t: Canna text dictionary (reading #POS[*FQ] word...)\n"
        "  -t   the tkk dictionary (TKK1: 256-byte blocks, no word classes)\n"
        "  -2   keep JIS level 2 kanji\n"
        "  -f   drop candidates whose pubdic frequency is below MINFQ\n"
        "  -m   drop more (frequency 0 given names, then surnames, then by frequency)\n"
        "       to fit in MAXBYTES\n");
    exit(2);
}

int main(int argc, char** argv)
{
    char const* out = 0;
    long maxb = 0;
    int minfq = 0;
    long minrk = 0;
    int i;
    long total;
    FILE* fp;
    char line[1024];
    if (kk_tab_init() < 0) {
        fprintf(stderr, "mkkkdic: bad table\n");
        return 1;
    }
    for (i = 1; i < argc && argv[i][0] == '-'; ++i) {
        if (strcmp(argv[i], "-2") == 0) {
            s_level = 2;
        } else if (strcmp(argv[i], "-t") == 0) {
            s_tkk = 1;
        } else if (strcmp(argv[i], "-f") == 0 && i + 1 < argc) {
            minfq = atoi(argv[++i]) + 2;
        } else if (strcmp(argv[i], "-m") == 0 && i + 1 < argc) {
            maxb = atol(argv[++i]);
        } else if (strcmp(argv[i], "-o") == 0 && i + 1 < argc) {
            out = argv[++i];
        } else {
            usage();
        }
    }
    if (!out || i >= argc)
        usage();
    for (; i < argc; ++i) {
        fp = fopen(argv[i], "rb");
        if (!fp) {
            fprintf(stderr, "mkkkdic: cannot open %s\n", argv[i]);
            return 1;
        }
        while (fgets(line, sizeof line, fp)) {
            if (is_tdic(argv[i]))
                add_tline(line);
            else
                add_line(line);
        }
        fclose(fp);
    }
    for (i = 0; i < s_nent; ++i)
        s_ent[i].rk = i;
    qsort(s_ent, (size_t)s_nent, sizeof(Ent), ent_cmp);
    dedup();
    rank();
    total = pack_any(minfq, 0, 0);
    if (maxb > 0 && total > maxb) {
        long lo = 0;
        long hi = s_nent;
        while (lo < hi) {
            long mid = lo + (hi - lo) / 2;
            if (pack_any(minfq, mid, 0) <= maxb)
                hi = mid;
            else
                lo = mid + 1;
        }
        minrk = lo;
        total = pack_any(minfq, minrk, 0);
    }
    s_imgsz = total;
    s_img = (unsigned char*)malloc((size_t)s_imgsz);
    if (!s_img)
        return 1;
    pack_any(minfq, minrk, 1);
    if (s_tkk) {
        int t;
        if (s_nidx > TKD_MAXIDX) {
            fprintf(stderr, "mkkkdic: too many blocks (%d)\n", s_nblk);
            return 1;
        }
        memcpy(s_img + TH_MAGIC, "TKK1", 4);
        put16be(s_img + TH_NBLK, s_nblk);
        put16be(s_img + TH_NIDX, s_nidx);
        put16be(s_img + TH_NREAD, s_nread);
        put16be(s_img + TH_NCAND, s_ncand > 65535 ? 65535 : s_ncand);
        s_img[TH_FLAGS] = (unsigned char)(s_level == 2 ? KF_LEVEL2 : 0);
        strcpy((char*)s_img + TH_NAME, "pubdic+ (C) 1994 Pubdic+ Project");
        for (t = 0; t < s_nidx; ++t)
            memcpy(s_img + TH_TOP + t * TKD_KEY, s_img + (long)(1 + t) * TKD_SEC, TKD_KEY);
    } else {
        memcpy(s_img + KH_MAGIC, "KKD1", 4);
        s_img[KH_VER] = KKD_VER;
        s_img[KH_BLKSHIFT] = 10;
        put16(s_img + KH_NBLK, s_nblk);
        put16(s_img + KH_IDXOFF, KKD_HDR);
        put16(s_img + KH_DATAOFF, ((KKD_HDR + (long)s_nblk * KKD_KEY + KKD_BLK - 1) / KKD_BLK) * KKD_BLK / 256);
        s_img[KH_FLAGS] = (unsigned char)(s_level == 2 ? KF_LEVEL2 : 0);
        s_img[KH_KEYLEN] = KKD_KEY;
        put16(s_img + KH_NREAD, s_nread);
        put16(s_img + KH_NCAND, s_ncand);
        strcpy((char*)s_img + KH_NAME, "pubdic+ (C) 1994 Pubdic+ Project");
    }
    fp = fopen(out, "wb");
    if (!fp || fwrite(s_img, 1, (size_t)s_imgsz, fp) != (size_t)s_imgsz) {
        fprintf(stderr, "mkkkdic: cannot write %s\n", out);
        return 1;
    }
    fclose(fp);
    printf("%s: %ld bytes, %d blocks, %ld readings, %ld candidates, %ld dropped (skipped: reading %ld, text %ld)\n",
        out, s_imgsz, s_nblk, s_nread, s_ncand, minrk, s_skip_y, s_skip_t);
    return 0;
}
