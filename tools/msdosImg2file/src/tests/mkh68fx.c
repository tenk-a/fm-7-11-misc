/* mkh68fx OUTDIR - Human68k test images (XDF, DIM, D88, SASI, SCSI) for run.sh */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#ifdef _WIN32
#include <direct.h>
#define MKDIR(p) _mkdir(p)
#else
#include <sys/stat.h>
#define MKDIR(p) mkdir(p, 0777)
#endif

typedef struct {
    uint8_t *img;
    long     base;
    int      bps, spc, nfats, res, rootent, spf, fat16;
    long     tot;
    unsigned next;
} Vol;

typedef struct {
    uint8_t *p;
    int      n;
    unsigned clu;
} Dir;

static char g_out[1024];

#define DATE_W ((46 << 9) | (12 << 5) | 7)
#define TIME_W ((12 << 11) | (34 << 5) | 28)

static void put16be(uint8_t *p, unsigned v) { p[0] = (uint8_t)(v >> 8); p[1] = (uint8_t)v; }
static void put32be(uint8_t *p, unsigned long v) { put16be(p, (unsigned)(v >> 16)); put16be(p + 2, (unsigned)(v & 0xFFFF)); }
static void put16le(uint8_t *p, unsigned v) { p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); }
static void put32le(uint8_t *p, unsigned long v) { put16le(p, (unsigned)(v & 0xFFFF)); put16le(p + 2, (unsigned)(v >> 16)); }

static void fail(char const* msg)
{
    fprintf(stderr, "mkh68fx: %s\n", msg);
    exit(1);
}

static void path_of(char* out, size_t sz, char const* name)
{
    snprintf(out, sz, "%s/%s", g_out, name);
}

static void write_file(char const* name, void const* data, long len)
{
    char p[1100];
    FILE *f;
    path_of(p, sizeof p, name);
    f = fopen(p, "wb");
    if (!f) fail(p);
    if (len && fwrite(data, 1, (size_t)len, f) != (size_t)len) fail(p);
    fclose(f);
}

static uint8_t *pattern(long n, int seed)
{
    uint8_t *b = (uint8_t *)malloc((size_t)n + 1);
    long i;
    for (i = 0; i < n; i++) b[i] = (uint8_t)((i * 7 + seed + (i >> 8)) & 255);
    return b;
}

static uint8_t *sec(Vol *v, long lba)
{
    return v->img + v->base + lba * v->bps;
}

static long fat_lba(Vol *v) { return v->res; }
static long root_lba(Vol *v) { return v->res + (long)v->nfats * v->spf; }
static long data_lba(Vol *v) { return root_lba(v) + ((long)v->rootent * 32 + v->bps - 1) / v->bps; }
static uint8_t *clu_ptr(Vol *v, unsigned c) { return sec(v, data_lba(v) + (long)(c - 2) * v->spc); }

static void fat_set(Vol *v, unsigned c, unsigned val)
{
    int k;
    for (k = 0; k < v->nfats; k++) {
        uint8_t *f = sec(v, fat_lba(v) + (long)k * v->spf);
        if (v->fat16) {
            put16be(f + c * 2, val);
        } else {
            unsigned o = c + c / 2;
            if (c & 1) {
                f[o] = (uint8_t)((f[o] & 0x0F) | ((val & 0x0F) << 4));
                f[o + 1] = (uint8_t)(val >> 4);
            } else {
                f[o] = (uint8_t)val;
                f[o + 1] = (uint8_t)((f[o + 1] & 0xF0) | ((val >> 8) & 0x0F));
            }
        }
    }
}

static void vol_init(Vol *v, int fatid)
{
    long s;
    int k;
    for (s = v->res; s < data_lba(v); s++) memset(sec(v, s), 0, (size_t)v->bps);
    for (k = 0; k < v->nfats; k++) {
        uint8_t *f = sec(v, fat_lba(v) + (long)k * v->spf);
        f[0] = (uint8_t)fatid;
        f[1] = 0xFF;
        f[2] = 0xFF;
        if (v->fat16) f[3] = 0xFF;
    }
    v->next = 2;
}

static unsigned store(Vol *v, void const* data, long len, int gap)
{
    long cb = (long)v->spc * v->bps, done = 0;
    unsigned first = 0, prev = 0;
    while (done < len) {
        unsigned c = v->next;
        long n = len - done < cb ? len - done : cb;
        v->next += gap ? 2 : 1;
        memcpy(clu_ptr(v, c), (uint8_t const*)data + done, (size_t)n);
        if (prev) fat_set(v, prev, c);
        else first = c;
        prev = c;
        done += n;
    }
    if (prev) fat_set(v, prev, v->fat16 ? 0xFFFF : 0xFFF);
    return first;
}

static void dir_entry(Dir *d, char const* name, int attr, unsigned clu, unsigned long size)
{
    uint8_t *e = d->p + (long)d->n * 32;
    char const* dot = strrchr(name, '.');
    size_t bl = dot && dot != name ? (size_t)(dot - name) : strlen(name);
    size_t i;
    if (!strcmp(name, ".") || !strcmp(name, "..")) { dot = NULL; bl = strlen(name); }
    memset(e, 0, 32);
    memset(e, ' ', 11);
    for (i = 0; i < bl && i < 8; i++) e[i] = (uint8_t)name[i];
    for (i = 8; i < bl && i < 18; i++) e[12 + i - 8] = (uint8_t)name[i];
    if (dot && dot != name)
        for (i = 0; i < 3 && dot[1 + i]; i++) e[8 + i] = (uint8_t)dot[1 + i];
    e[11] = (uint8_t)attr;
    put16le(e + 22, TIME_W);
    put16le(e + 24, DATE_W);
    put16le(e + 26, clu);
    put32le(e + 28, size);
    d->n++;
}

static void add_file(Vol *v, Dir *d, char const* name, void const* data, long len, int gap)
{
    unsigned c = len ? store(v, data, len, gap) : 0;
    dir_entry(d, name, 0x20, c, (unsigned long)len);
}

static Dir add_dir(Vol *v, Dir *parent, char const* name)
{
    Dir d;
    unsigned c = v->next++;
    d.p = clu_ptr(v, c);
    d.n = 0;
    d.clu = c;
    memset(d.p, 0, (size_t)v->spc * v->bps);
    fat_set(v, c, v->fat16 ? 0xFFFF : 0xFFF);
    dir_entry(parent, name, 0x10, c, 0);
    dir_entry(&d, ".", 0x10, c, 0);
    dir_entry(&d, "..", 0x10, parent->clu, 0);
    return d;
}

static char const* const s_jp = "\x93\xFA\x96\x7B\x8C\xEA\x83\x74\x83\x40\x83\x43\x83\x8B\x96\xBC.TXT";
static char const* const s_jpu = "\xE6\x97\xA5\xE6\x9C\xAC\xE8\xAA\x9E\xE3\x83\x95\xE3\x82\xA1\xE3\x82\xA4\xE3\x83\xAB\xE5\x90\x8D.TXT";

static void fill_set(Vol *v, int expect)
{
    Dir root, sub, deep, jp;
    uint8_t *big = pattern(40000, 1), *x = pattern(1500, 9);
    char const* readme = "hello from Human68k\r\n";
    char const* lng = "a file with an 18+3 name\r\n";
    char const* jtxt = "shift_jis name\r\n";
    char inner[600];
    int i;
    inner[0] = 0;
    for (i = 0; i < 40; i++) strcat(inner, "inner file\r\n");
    root.p = sec(v, root_lba(v));
    root.n = 0;
    root.clu = 0;
    dir_entry(&root, "Human68k_Ver3", 0x08, 0, 0);
    add_file(v, &root, "README.TXT", readme, (long)strlen(readme), 0);
    add_file(v, &root, "BIG.BIN", big, 40000, 1);
    add_file(v, &root, "LONGNAMEFILE_1234.DOC", lng, (long)strlen(lng), 0);
    add_file(v, &root, "ZERO.TXT", "", 0, 0);
    sub = add_dir(v, &root, "SUB");
    add_file(v, &sub, "INNER.TXT", inner, (long)strlen(inner), 0);
    deep = add_dir(v, &sub, "DEEPDIRECTORY_NAME");
    add_file(v, &deep, "X.DAT", x, 1500, 0);
    jp = add_dir(v, &root, "JP");
    add_file(v, &jp, s_jp, jtxt, (long)strlen(jtxt), 0);
    if (expect) {
        char p[1100];
        path_of(p, sizeof p, "expected");
        MKDIR(p);
        path_of(p, sizeof p, "expected/SUB");
        MKDIR(p);
        path_of(p, sizeof p, "expected/SUB/DEEPDIRECTORY_NAME");
        MKDIR(p);
        write_file("expected/README.TXT", readme, (long)strlen(readme));
        write_file("expected/BIG.BIN", big, 40000);
        write_file("expected/LONGNAMEFILE_1234.DOC", lng, (long)strlen(lng));
        write_file("expected/ZERO.TXT", "", 0);
        write_file("expected/SUB/INNER.TXT", inner, (long)strlen(inner));
        write_file("expected/SUB/DEEPDIRECTORY_NAME/X.DAT", x, 1500);
        write_file("expected/jpname.txt", s_jpu, (long)strlen(s_jpu));
    }
    free(big);
    free(x);
}

static void boot_x68ipl(uint8_t *s, Vol *v, int media, int spt)
{
    static uint8_t const head[] = { 0x60, 0x3C, 0x90, 'X', '6', '8', 'I', 'P', 'L', '3', '0' };
    memcpy(s, head, sizeof head);
    put16le(s + 0x0B, (unsigned)v->bps);
    s[0x0D] = (uint8_t)v->spc;
    put16le(s + 0x0E, (unsigned)v->res);
    s[0x10] = (uint8_t)v->nfats;
    put16le(s + 0x11, (unsigned)v->rootent);
    put16le(s + 0x13, (unsigned)v->tot);
    s[0x15] = (uint8_t)media;
    s[0x16] = (uint8_t)v->spf;
    put16be(s + 0x17, (unsigned)spt);
    put16be(s + 0x19, 2);
}

static void boot_hudson(uint8_t *s, Vol *v, int fatid, unsigned long start)
{
    s[0] = 0x60;
    s[1] = 0x1E;
    memcpy(s + 2, "Hudson soft 2.00", 16);
    put16be(s + 0x12, (unsigned)v->bps);
    s[0x14] = (uint8_t)v->spc;
    s[0x15] = (uint8_t)v->nfats;
    put16be(s + 0x16, (unsigned)v->res);
    put16be(s + 0x18, (unsigned)v->rootent);
    put16be(s + 0x1A, v->tot < 65536 ? (unsigned)v->tot : 0);
    s[0x1C] = (uint8_t)fatid;
    s[0x1D] = (uint8_t)v->spf;
    put32be(s + 0x1E, v->tot < 65536 ? start : (unsigned long)v->tot);
    put32be(s + 0x22, start);
}

static uint8_t *floppy(int bps, long tot, int spc, int nfats, int rootent, int spf, int fatid, int boot, int spt, int expect)
{
    uint8_t *img = (uint8_t *)malloc((size_t)(bps * tot));
    Vol v;
    memset(img, 0xE5, (size_t)(bps * tot));
    memset(&v, 0, sizeof v);
    v.img = img;
    v.bps = bps;
    v.spc = spc;
    v.nfats = nfats;
    v.res = 1;
    v.rootent = rootent;
    v.spf = spf;
    v.tot = tot;
    memset(img, 0, (size_t)bps);
    switch (boot) {
    case 0:
        boot_x68ipl(img, &v, fatid, spt);
        break;
    case 1:
        img[0] = 0x60;
        img[1] = 0x20;
        memcpy(img + 2, "2HDE v1.1", 9);
        put16le(img + 0x0C, (unsigned)bps);
        img[0x16] = 0x03;
        break;
    default:
        boot_hudson(img, &v, fatid, 0);
        break;
    }
    vol_init(&v, fatid);
    fill_set(&v, expect);
    return img;
}

static void write_dim(char const* name, uint8_t const* img, int type, int bpt, int ntrk)
{
    uint8_t h[256];
    uint8_t *out = (uint8_t *)malloc((size_t)(256 + (long)bpt * ntrk));
    long o = 256;
    int t, k;
    memset(h, 0, sizeof h);
    h[0] = (uint8_t)type;
    memcpy(h + 0xAB, "DIFC HEADER  ", 13);
    h[0xFE] = 0x19;
    for (t = 0; t < ntrk; t++) {
        uint8_t const* p = img + (long)t * bpt;
        for (k = 0; k < bpt && p[k] == 0xE5; k++) {
        }
        if (k == bpt) continue;
        h[1 + t] = 1;
        memcpy(out + o, p, (size_t)bpt);
        o += bpt;
    }
    memcpy(out, h, 256);
    write_file(name, out, o);
    free(out);
}

static void write_d88(char const* name, uint8_t const* img, int bps, int spt, int ntrk)
{
    long size = 0x2B0 + (long)ntrk * spt * (16 + bps), o = 0x2B0;
    uint8_t *d = (uint8_t *)calloc((size_t)size, 1);
    int t, s, n = bps == 1024 ? 3 : bps == 512 ? 2 : 1;
    memcpy(d, "H68TEST", 7);
    d[0x1B] = 0x20;
    put32le(d + 0x1C, (unsigned long)size);
    for (t = 0; t < ntrk; t++) {
        put32le(d + 0x20 + t * 4, (unsigned long)o);
        for (s = 0; s < spt; s++) {
            uint8_t *h = d + o;
            h[0] = (uint8_t)(t / 2);
            h[1] = (uint8_t)(t % 2);
            h[2] = (uint8_t)(s + 1);
            h[3] = (uint8_t)n;
            put16le(h + 4, (unsigned)spt);
            put16le(h + 14, (unsigned)bps);
            memcpy(h + 16, img + ((long)t * spt + s) * bps, (size_t)bps);
            o += 16 + bps;
        }
    }
    write_file(name, d, size);
    free(d);
}

static void sasi(void)
{
    long size = 10441728L, recs = size / 256;
    uint8_t *img = (uint8_t *)calloc((size_t)size, 1);
    uint8_t *t = img + 0x400;
    Vol v;
    img[0] = 0x60;
    memcpy(t, "X68K", 4);
    put32be(t + 4, (unsigned long)recs);
    put32be(t + 8, (unsigned long)recs);
    put32be(t + 12, 0xAF50);
    memcpy(t + 16, "Human68k", 8);
    put32be(t + 24, 0x21);
    put32be(t + 28, (unsigned long)(recs - 0x21));
    memset(&v, 0, sizeof v);
    v.img = img;
    v.base = 0x2100;
    v.bps = 1024;
    v.spc = 1;
    v.nfats = 2;
    v.res = 1;
    v.rootent = 512;
    v.spf = 20;
    v.tot = (recs - 0x21) * 256 / 1024;
    v.fat16 = 1;
    boot_hudson(img + v.base, &v, 0xF8, 0x21);
    vol_init(&v, 0xF8);
    fill_set(&v, 0);
    write_file("h68_sasi.hdf", img, size);
    free(img);
}

static void scsi_part(uint8_t *img, long start, long secs, int second)
{
    Vol v;
    memset(&v, 0, sizeof v);
    v.img = img;
    v.base = start * 1024;
    v.bps = 1024;
    v.spc = 1;
    v.nfats = 2;
    v.res = 1;
    v.rootent = 512;
    v.spf = (int)((secs + 2) * 2 / 1024 + 1);
    v.tot = secs;
    v.fat16 = 1;
    boot_hudson(img + v.base, &v, 0xF7, (unsigned long)start);
    vol_init(&v, 0xF7);
    if (second) {
        Dir root;
        char const* p2 = "second partition\r\n";
        root.p = sec(&v, root_lba(&v));
        root.n = 0;
        root.clu = 0;
        add_file(&v, &root, "P2.TXT", p2, (long)strlen(p2), 0);
        write_file("expected_p2.txt", p2, (long)strlen(p2));
    } else {
        fill_set(&v, 0);
    }
}

static void scsi(void)
{
    long secs = 6144, size = 0x8000 + 2 * secs * 1024;
    uint8_t *img = (uint8_t *)calloc((size_t)size, 1);
    uint8_t *t = img + 0x800;
    memcpy(img, "X68SCSI1", 8);
    put16be(img + 8, 512);
    put32be(img + 10, (unsigned long)(size / 512));
    put16be(img + 14, 0x0100);
    memcpy(img + 16, "Human68K SCSI-DISK test", 23);
    memcpy(t, "X68K", 4);
    put32be(t + 4, (unsigned long)(32 + 2 * secs));
    put32be(t + 8, (unsigned long)(size / 1024));
    put32be(t + 12, (unsigned long)(size / 1024));
    memcpy(t + 16, "Human68k", 8);
    put32be(t + 24, 32);
    put32be(t + 28, (unsigned long)secs);
    memcpy(t + 32, "Human68k", 8);
    put32be(t + 40, (unsigned long)(32 + secs));
    put32be(t + 44, (unsigned long)secs);
    scsi_part(img, 32, secs, 0);
    scsi_part(img, 32 + secs, secs, 1);
    write_file("h68_scsi.hds", img, size);
    free(img);
}

int main(int argc, char *argv[])
{
    uint8_t *img;
    if (argc != 2) fail("usage: mkh68fx OUTDIR");
    snprintf(g_out, sizeof g_out, "%s", argv[1]);
    MKDIR(g_out);
    img = floppy(1024, 1232, 1, 2, 192, 2, 0xFE, 0, 8, 1);
    write_file("h68_2hd.xdf", img, 1024L * 1232);
    write_dim("h68_2hd.dim", img, 0, 8192, 154);
    write_d88("h68_2hd.d88", img, 1024, 8, 154);
    free(img);
    img = floppy(1024, 1440, 1, 2, 192, 3, 0xF8, 1, 9, 0);
    write_file("h68_2hde.xdf", img, 1024L * 1440);
    free(img);
    img = floppy(512, 2880, 1, 2, 224, 9, 0xF0, 0, 18, 0);
    write_file("h68_2hq.xdf", img, 512L * 2880);
    write_dim("h68_2hq.dim", img, 9, 9216, 160);
    free(img);
    img = floppy(1024, 1280, 1, 2, 192, 2, 0xFE, 2, 8, 0);
    write_file("h68_2hda.xdf", img, 1024L * 1280);
    free(img);
    sasi();
    scsi();
    return 0;
}
