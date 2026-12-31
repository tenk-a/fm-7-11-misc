/* d77img - convert raw disk images and D77 (D88) images both ways */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>

#define HEADS 2
#define HDRSIZE 0x2B0
#define MAXTRK 164
#define UNF_TRACKS 84
#define UNF_TRKSIZE 0x1600L
#define UNF_TRKSIZE_HD 0x2000L

typedef struct {
    int t, c, h, r, n, stat;
    uint8_t const* data;
    long len;
} Sec;

typedef struct {
    char const* name;
    int ntrk, t0secs, t0size, secs, size, type;
} Layout;

static Layout const s_lay[] = {
    {"2D", 80, 16, 256, 16, 256, 0x00},
    {"2DD", 160, 16, 256, 16, 256, 0x10},
    {"2HD", 154, 26, 256, 26, 256, 0x20},
    {"2HD 512", 154, 15, 512, 15, 512, 0x20},
    {"2HD 1024", 154, 8, 1024, 8, 1024, 0x20},
    {"FM-11 2HD 256", 154, 26, 128, 26, 256, 0x20},
    {"FM-11 2HD 512", 154, 26, 128, 15, 512, 0x20},
    {"FM-11 2HD 1024", 154, 26, 128, 8, 1024, 0x20},
    {0, 0, 0, 0, 0, 0, 0}
};

static char const* const s_use =
    "d77img: convert raw disk images to D77 (D88) and D77 to raw images\n"
    "usage: d77img to-d77 IN.IMG OUT.D77 [--name NAME] [--interleave N]\n"
    "                     [--boot-interleave N]\n"
    "       d77img to-img IN.D77 OUT.IMG      (to-2d is the same)\n"
    "       d77img info   IN.D77\n"
    "       d77img unformatted OUT.D77 [--name NAME] [--media 2d|2dd|2hd]\n"
    "raw: 327680 (2D), 655360 (2DD), 1025024 (2HD: 77 x 2 x 26 x 256),\n"
    "     1182720 (2HD: 15 x 512), 1261568 (2HD: 8 x 1024) bytes,\n"
    "     or FM-11 2HD: track 0 26 x 128 (FM), the others 26 x 256 (1021696),\n"
    "     15 x 512 (1178368) or 8 x 1024 (1256704)\n";

static void put16(uint8_t *p, unsigned v) { p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); }
static void put32(uint8_t *p, uint32_t v) { put16(p, v & 0xFFFF); put16(p + 2, v >> 16); }
static unsigned get16(uint8_t const* p) { return p[0] | (p[1] << 8); }
static uint32_t get32(uint8_t const* p) { return get16(p) | ((uint32_t)get16(p + 2) << 16); }

static int die(char const* msg, char const* arg)
{
    fprintf(stderr, "d77img: %s%s%s\n", msg, arg ? " " : "", arg ? arg : "");
    exit(1);
    return 1;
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
    if (!fp || (n && fwrite(p, 1, (size_t)n, fp) != (size_t)n)) die("cannot write", path);
    fclose(fp);
}

static void put_name(uint8_t *hdr, char const* name)
{
    int i;
    for (i = 0; i < 16 && name[i]; ++i)
        hdr[i] = (uint8_t)((unsigned char)name[i] < 0x80 ? name[i] : '?');
}

static int ss_n(int size)
{
    return size == 128 ? 0 : size == 256 ? 1 : size == 512 ? 2 : 3;
}

static long lay_bytes(Layout const* l)
{
    return (long)l->t0secs * l->t0size + (long)(l->ntrk - 1) * l->secs * l->size;
}

static long trk_off(Layout const* l, int t)
{
    return t ? (long)l->t0secs * l->t0size + (long)(t - 1) * l->secs * l->size : 0;
}

static void slot_order(int ilv, int secs, int *ord)
{
    int slot = 0, r, step;
    if (!ilv)
        ilv = 1;
    step = (ilv % secs + secs) % secs;
    memset(ord, 0, sizeof(int) * (size_t)secs);
    for (r = 1; r <= secs; ++r) {
        while (ord[slot])
            slot = (slot + 1) % secs;
        ord[slot] = r;
        slot = (slot + step) % secs;
    }
}

static void cmd_to_d77(char const* src, char const* dst, char const* name, int ilv, int boot_ilv)
{
    long len, total;
    uint8_t *raw = load(src, &len), *d, *p;
    Layout const* l;
    int t, k, r, ord[32];
    for (l = s_lay; l->name && lay_bytes(l) != len; ++l)
        ;
    if (!l->name) {
        fputs(s_use, stderr);
        die("unknown raw image size", src);
    }
    total = HDRSIZE + (long)l->t0secs * (16 + l->t0size) + (long)(l->ntrk - 1) * l->secs * (16 + l->size);
    d = (uint8_t*)calloc(1, (size_t)total);
    put_name(d, name);
    d[0x1B] = (uint8_t)l->type;
    put32(d + 0x1C, (uint32_t)total);
    p = d + HDRSIZE;
    for (t = 0; t < l->ntrk; ++t) {
        int secs = t ? l->secs : l->t0secs, size = t ? l->size : l->t0size;
        put32(d + 0x20 + 4 * t, (uint32_t)(p - d));
        slot_order(t < HEADS ? boot_ilv : ilv, secs, ord);
        for (k = 0; k < secs; ++k) {
            r = ord[k];
            p[0] = (uint8_t)(t / HEADS); p[1] = (uint8_t)(t % HEADS); p[2] = (uint8_t)r; p[3] = (uint8_t)ss_n(size);
            put16(p + 4, (unsigned)secs);
            p[6] = (uint8_t)(size == 128 ? 0x40 : 0);
            put16(p + 14, (unsigned)size);
            memcpy(p + 16, raw + trk_off(l, t) + (long)(r - 1) * size, (size_t)size);
            p += 16 + size;
        }
    }
    save(dst, d, total);
    printf("%s: %s, D77 of %s\n", dst, l->name, src);
}

static void cmd_unformatted(char const* dst, char const* name, char const* media)
{
    int hd = !strcmp(media, "2hd"), dd = !strcmp(media, "2dd");
    int n = hd ? 154 : dd ? MAXTRK : UNF_TRACKS, i;
    long sz = hd ? UNF_TRKSIZE_HD : UNF_TRKSIZE, total = HDRSIZE + (long)n * sz;
    uint8_t *d = (uint8_t*)calloc(1, (size_t)total);
    put_name(d, name);
    if (hd) d[0x1B] = 0x20;
    else if (dd) d[0x1B] = 0x10;
    put32(d + 0x1C, (uint32_t)total);
    for (i = 0; i < n; ++i)
        put32(d + 0x20 + 4 * i, (uint32_t)(HDRSIZE + i * sz));
    save(dst, d, total);
}

typedef void (*SecFn)(Sec const*, void*);

static void sectors(uint8_t const* d, long size, SecFn fn, void *arg)
{
    uint32_t offs[MAXTRK], first, fsz;
    int t, any = 0;
    unsigned k, nsec;
    if (size < 0x20 + 4 * MAXTRK) die("truncated d77", 0);
    fsz = get32(d + 0x1C);
    first = fsz;
    for (t = 0; t < MAXTRK; ++t) {
        offs[t] = get32(d + 0x20 + 4 * t);
        if (offs[t] && (!any || offs[t] < first)) { first = offs[t]; any = 1; }
    }
    for (t = 0; t < MAXTRK; ++t) {
        long off = (long)offs[t];
        if (!off || off >= (long)fsz || (long)(0x20 + 4 * t) >= (long)first) continue;
        if (off + 6 > size) die("truncated d77", 0);
        nsec = get16(d + off + 4);
        for (k = 0; k < nsec; ++k) {
            Sec s;
            long ln, a, b;
            if (off + 16 > size) die("truncated d77", 0);
            s.t = t; s.c = d[off]; s.h = d[off + 1]; s.r = d[off + 2]; s.n = d[off + 3]; s.stat = d[off + 8];
            ln = get16(d + off + 14);
            a = off + 16 < size ? off + 16 : size;
            b = off + 16 + ln < size ? off + 16 + ln : size;
            s.data = d + a;
            s.len = b - a;
            fn(&s, arg);
            off += 16 + ln;
        }
    }
}

typedef struct { uint8_t *raw; Layout l; int got[3][2]; } ToRaw;

static void scan_fn(Sec const* s, void *arg)
{
    ToRaw *x = (ToRaw*)arg;
    if (s->t < 3 && s->len > 0) {
        if (s->r > x->got[s->t][0]) x->got[s->t][0] = s->r;
        x->got[s->t][1] = (int)s->len;
    }
}

static void to_raw_fn(Sec const* s, void *arg)
{
    ToRaw *x = (ToRaw*)arg;
    int secs = s->t ? x->l.secs : x->l.t0secs, size = s->t ? x->l.size : x->l.t0size;
    if (s->t < x->l.ntrk && s->r >= 1 && s->r <= secs && s->len == size)
        memcpy(x->raw + trk_off(&x->l, s->t) + (long)(s->r - 1) * size, s->data, (size_t)size);
}

static void cmd_to_img(char const* src, char const* dst)
{
    long len, n;
    uint8_t *d = load(src, &len);
    ToRaw x;
    int type = len > 0x1B ? d[0x1B] : 0;
    memset(&x, 0, sizeof x);
    sectors(d, len, scan_fn, &x);
    x.l.ntrk = type == 0x20 ? 154 : type == 0x10 ? 160 : 80;
    x.l.t0secs = x.got[0][0];
    x.l.t0size = x.got[0][1];
    x.l.secs = x.got[1][0] ? x.got[1][0] : x.got[2][0];
    x.l.size = x.got[1][1] ? x.got[1][1] : x.got[2][1];
    if (!x.l.t0secs || !x.l.secs) die("no sectors on track 0 / 1", src);
    n = lay_bytes(&x.l);
    x.raw = (uint8_t*)calloc(1, (size_t)n);
    sectors(d, len, to_raw_fn, &x);
    save(dst, x.raw, n);
    printf("%s: %ld bytes (track 0: %d x %d, others %d x %d, %d tracks)\n", dst, n, x.l.t0secs, x.l.t0size, x.l.secs, x.l.size, x.l.ntrk);
}

static void info_fn(Sec const* s, void *arg)
{
    (void)arg;
    if (s->r == 1)
        printf("track %3d: C%d H%d first R%d N%d size %ld status 0x%x\n", s->t, s->c, s->h, s->r, s->n, s->len, s->stat);
}

static void cmd_info(char const* src)
{
    long len;
    uint8_t *d = load(src, &len);
    char name[18];
    int i;
    if (len <= 0x1F) die("truncated d77", 0);
    for (i = 0; i < 17 && d[i]; ++i) name[i] = (char)d[i];
    name[i] = 0;
    printf("name '%s' type 0x%02x size %lu\n", name, d[0x1B], (unsigned long)get32(d + 0x1C));
    sectors(d, len, info_fn, 0);
}

int main(int argc, char **argv)
{
    char const* name = 0, *media = "2d";
    char const* pos[3];
    int i, np = 0, ilv = 1, boot_ilv = 1;
    for (i = 2; i < argc; ++i) {
        if (!strcmp(argv[i], "--name") && i + 1 < argc) name = argv[++i];
        else if (!strcmp(argv[i], "--interleave") && i + 1 < argc) ilv = atoi(argv[++i]);
        else if (!strcmp(argv[i], "--boot-interleave") && i + 1 < argc) boot_ilv = atoi(argv[++i]);
        else if (!strcmp(argv[i], "--media") && i + 1 < argc) media = argv[++i];
        else if (np < 3) pos[np++] = argv[i];
        else np = 99;
    }
    if (argc < 2) { fputs(s_use, stderr); return 1; }
    if (strcmp(media, "2d") && strcmp(media, "2dd") && strcmp(media, "2hd")) return die("bad --media", media);
    if (!strcmp(argv[1], "to-d77") && np == 2) cmd_to_d77(pos[0], pos[1], name ? name : "FLEX", ilv, boot_ilv);
    else if ((!strcmp(argv[1], "to-img") || !strcmp(argv[1], "to-2d")) && np == 2) cmd_to_img(pos[0], pos[1]);
    else if (!strcmp(argv[1], "info") && np == 1) cmd_info(pos[0]);
    else if (!strcmp(argv[1], "unformatted") && np == 1) cmd_unformatted(pos[0], name ? name : "NEW", media);
    else { fputs(s_use, stderr); return 1; }
    return 0;
}
