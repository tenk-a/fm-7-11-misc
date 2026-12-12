/* mkfixtures OUTDIR - MS-DOS test images (FD, PC-98 2HD, HDD, D88, imh, imi, zip) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <zlib.h>
#ifdef _WIN32
#include <direct.h>
#define MKDIR(p) _mkdir(p)
#else
#include <sys/stat.h>
#define MKDIR(p) mkdir(p, 0777)
#endif

typedef struct Node {
    char const*        name;
    char const*        lname;
    uint8_t const*     data;
    long               len;
    struct Node*       kids;
    int                nkids;
    unsigned           clu;
} Node;

typedef struct {
    int      bps, spc, res, nfats, rootent;
    long     total;
    int      media, spf, spt, heads;
} Geo;

typedef struct {
    Geo      g;
    int      bits, bpb;
    long     hidden;
    uint8_t *img;
    uint8_t *fat;
    long     data0;
    unsigned next;
} Vol;

typedef struct {
    char const*    name;
    uint8_t const* data;
    long           len;
} ZipIn;

typedef struct {
    uint8_t *p;
    long     n, cap;
} Buf;

static char g_out[1024];

#define ZIP_TIME ((12 << 11) | (0 << 5) | 0)
#define ZIP_DATE ((46 << 9) | (11 << 5) | 22)

static void fail(char const* msg)
{
    fprintf(stderr, "mkfixtures: %s\n", msg);
    exit(1);
}

static void put16le(uint8_t* p, unsigned v) { p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); }
static void put32le(uint8_t* p, unsigned long v) { put16le(p, (unsigned)(v & 0xFFFF)); put16le(p + 2, (unsigned)(v >> 16)); }

static void *xcalloc(long n)
{
    void *p = calloc((size_t)n + 1, 1);
    if (!p) fail("out of memory");
    return p;
}

static void mkdir_p(char const* path)
{
    char p[1100];
    char *s;
    snprintf(p, sizeof p, "%s", path);
    for (s = p + 1; *s; s++) {
        if (*s == '/') {
            *s = 0;
            MKDIR(p);
            *s = '/';
        }
    }
    MKDIR(p);
}

static void write_file(char const* name, void const* data, long len)
{
    char p[1100];
    char *s;
    FILE *f;
    snprintf(p, sizeof p, "%s/%s", g_out, name);
    s = strrchr(p, '/');
    *s = 0;
    mkdir_p(p);
    *s = '/';
    f = fopen(p, "wb");
    if (!f) fail(p);
    if (len && fwrite(data, 1, (size_t)len, f) != (size_t)len) fail(p);
    fclose(f);
}

static void write_str(char const* name, char const* s)
{
    write_file(name, s, (long)strlen(s));
}

static uint8_t *read_file(char const* name, long* len)
{
    char p[1100];
    FILE *f;
    uint8_t *b;
    snprintf(p, sizeof p, "%s/%s", g_out, name);
    f = fopen(p, "rb");
    if (!f) fail(p);
    fseek(f, 0, SEEK_END);
    *len = ftell(f);
    fseek(f, 0, SEEK_SET);
    b = (uint8_t *)xcalloc(*len);
    if (*len && fread(b, 1, (size_t)*len, f) != (size_t)*len) fail(p);
    fclose(f);
    return b;
}

static uint8_t *pattern(long n, int seed)
{
    uint8_t *b = (uint8_t *)xcalloc(n);
    long i;
    for (i = 0; i < n; i++) b[i] = (uint8_t)((i * 7 + seed + (i >> 8)) & 255);
    return b;
}

static void fat_entry_set(uint8_t* fat, int bits, unsigned c, unsigned v)
{
    if (bits == 12) {
        unsigned o = c * 3 / 2;
        if (c & 1) {
            fat[o] = (uint8_t)((fat[o] & 0x0F) | ((v & 0x0F) << 4));
            fat[o + 1] = (uint8_t)(v >> 4);
        } else {
            fat[o] = (uint8_t)(v & 255);
            fat[o + 1] = (uint8_t)((fat[o + 1] & 0xF0) | (v >> 8));
        }
    } else {
        put16le(fat + c * 2, v);
    }
}

static unsigned eoc(Vol* v)
{
    return v->bits == 12 ? 0xFFF : 0xFFFF;
}

static long cluster_off(Vol* v, unsigned c)
{
    return (v->data0 + (long)(c - 2) * v->g.spc) * v->g.bps;
}

static void vol_init(Vol* v, Geo const* g, int bits, int bpb, long hidden)
{
    long rootsec;
    v->g = *g;
    v->bits = bits;
    v->bpb = bpb;
    v->hidden = hidden;
    v->img = (uint8_t *)xcalloc(g->total * g->bps);
    v->fat = (uint8_t *)xcalloc((long)g->spf * g->bps);
    v->fat[0] = (uint8_t)g->media;
    v->fat[1] = 0xFF;
    v->fat[2] = 0xFF;
    if (bits != 12) v->fat[3] = 0xFF;
    rootsec = ((long)g->rootent * 32 + g->bps - 1) / g->bps;
    v->data0 = g->res + (long)g->nfats * g->spf + rootsec;
    v->next = 2;
}

static unsigned alloc_data(Vol* v, uint8_t const* data, long len)
{
    long cb = (long)v->g.spc * v->g.bps;
    long n = (len + cb - 1) / cb;
    long k;
    unsigned first = v->next;
    if (!n) return 0;
    for (k = 0; k < n; k++) {
        unsigned c = first + (unsigned)k;
        long chunk = len - k * cb < cb ? len - k * cb : cb;
        fat_entry_set(v->fat, v->bits, c, k == n - 1 ? eoc(v) : c + 1);
        memcpy(v->img + cluster_off(v, c), data + k * cb, (size_t)chunk);
    }
    v->next += (unsigned)n;
    return first;
}

static void mk_ent(uint8_t* e, uint8_t const* short11, int attr, unsigned clu, long size)
{
    memset(e, 0, 32);
    memcpy(e, short11, 11);
    e[11] = (uint8_t)attr;
    put16le(e + 22, (12 << 11) | (30 << 5) | 5);
    put16le(e + 24, (46 << 9) | (11 << 5) | 22);
    put16le(e + 26, clu);
    put32le(e + 28, (unsigned long)size);
}

static void short_name(uint8_t* out, char const* name)
{
    char const* dot = strchr(name, '.');
    int nb = dot ? (int)(dot - name) : (int)strlen(name);
    int i;
    memset(out, ' ', 11);
    for (i = 0; i < nb && i < 8; i++) out[i] = (uint8_t)name[i];
    if (dot) {
        for (i = 0; dot[1 + i] && dot[1 + i] != '.' && i < 3; i++) out[8 + i] = (uint8_t)dot[1 + i];
    }
}

static int lfn_entries(uint8_t* out, char const* lname, uint8_t const* short11)
{
    static int const pos[13] = { 1, 3, 5, 7, 9, 14, 16, 18, 20, 22, 24, 28, 30 };
    unsigned units[260];
    int nu = 0, n, k, j;
    unsigned s = 0;
    for (j = 0; j < 11; j++) s = ((((s & 1) << 7) + (s >> 1) + short11[j]) & 255);
    for (j = 0; lname[j]; j++) {
        unsigned c = (uint8_t)lname[j];
        if (c >= 0xE0) {
            c = ((c & 0x0F) << 12) | ((lname[j + 1] & 0x3F) << 6) | (lname[j + 2] & 0x3F);
            j += 2;
        } else if (c >= 0xC0) {
            c = ((c & 0x1F) << 6) | (lname[j + 1] & 0x3F);
            j++;
        }
        units[nu++] = c;
    }
    units[nu++] = 0;
    while (nu % 13) units[nu++] = 0xFFFF;
    n = nu / 13;
    for (k = n; k >= 1; k--) {
        uint8_t *e = out + (n - k) * 32;
        memset(e, 0, 32);
        e[0] = (uint8_t)(k | (k == n ? 0x40 : 0));
        e[11] = 0x0F;
        e[13] = (uint8_t)s;
        for (j = 0; j < 13; j++) put16le(e + pos[j], units[(k - 1) * 13 + j]);
    }
    return n * 32;
}

static int dirents(Vol* v, Node* kids, int nkids, uint8_t* out)
{
    int n = 0, i;
    for (i = 0; i < nkids; i++) {
        Node *nd = &kids[i];
        uint8_t sn[11];
        short_name(sn, nd->name);
        if (nd->kids) {
            uint8_t blob[4096];
            int bl;
            unsigned first = v->next++;
            fat_entry_set(v->fat, v->bits, first, eoc(v));
            mk_ent(blob, (uint8_t const*)".          ", 0x10, first, 0);
            mk_ent(blob + 32, (uint8_t const*)"..         ", 0x10, 0, 0);
            bl = 64 + dirents(v, nd->kids, nd->nkids, blob + 64);
            if (bl > v->g.spc * v->g.bps) fail("directory too large for one cluster");
            memcpy(v->img + cluster_off(v, first), blob, (size_t)bl);
            nd->clu = first;
            mk_ent(out + n, sn, 0x10, first, 0);
            n += 32;
        } else {
            if (nd->lname) n += lfn_entries(out + n, nd->lname, sn);
            nd->clu = alloc_data(v, nd->data, nd->len);
            mk_ent(out + n, sn, 0x20, nd->clu, nd->len);
            n += 32;
        }
    }
    return n;
}

static uint8_t *vol_build(Vol* v, Node* root, int nroot)
{
    Geo const* g = &v->g;
    uint8_t ents[4096];
    int rl = dirents(v, root, nroot, ents);
    uint8_t *b = v->img;
    int k;
    if (rl > g->rootent * 32) fail("root too large");
    memcpy(v->img + (g->res + (long)g->nfats * g->spf) * g->bps, ents, (size_t)rl);
    for (k = 0; k < g->nfats; k++)
        memcpy(v->img + (g->res + (long)k * g->spf) * g->bps, v->fat, (size_t)g->spf * g->bps);
    memset(b, 0, (size_t)g->bps);
    b[0] = 0xEB;
    b[1] = 0x3C;
    b[2] = 0x90;
    if (v->bpb) {
        memcpy(b + 3, "MSDOS4.0", 8);
        put16le(b + 0x0B, g->bps);
        b[0x0D] = (uint8_t)g->spc;
        put16le(b + 0x0E, g->res);
        b[0x10] = (uint8_t)g->nfats;
        put16le(b + 0x11, g->rootent);
        put16le(b + 0x13, g->total < 65536 ? (unsigned)g->total : 0);
        b[0x15] = (uint8_t)g->media;
        put16le(b + 0x16, g->spf);
        put16le(b + 0x18, g->spt);
        put16le(b + 0x1A, g->heads);
        put32le(b + 0x1C, (unsigned long)v->hidden);
        put32le(b + 0x20, g->total < 65536 ? 0 : (unsigned long)g->total);
    }
    b[510] = 0x55;
    b[511] = 0xAA;
    return v->img;
}

static long vol_size(Vol const* v)
{
    return v->g.total * v->g.bps;
}

static long lba_of_cluster(Vol const* v, unsigned c)
{
    return v->data0 + (long)(c - 2) * v->g.spc;
}

static char *imh_text(int spt, long const* bad, int nbad, int tracks)
{
    static char const digits[] = "0123456789abcdefghijklmnopqrstuvwxyz";
    char *s = (char *)xcalloc((long)(tracks + 1) * (spt + 8));
    char *p = s;
    int t, i, k;
    p += sprintf(p, "   ");
    for (i = 0; i < spt; i++) *p++ = digits[i % 36];
    *p++ = '\n';
    for (t = 0; t < tracks; t++) {
        p += sprintf(p, "%2d ", t);
        for (i = 0; i < spt; i++) {
            char c = '.';
            for (k = 0; k < nbad; k++) {
                if (bad[k] == (long)t * spt + i) c = 'x';
            }
            *p++ = c;
        }
        *p++ = '\n';
    }
    *p = 0;
    return s;
}

static uint8_t *to_d88(uint8_t const* raw, int bps, int spt, int heads, int cyls,
                       int bad_c, int bad_h, int bad_r, int media, long* outlen)
{
    int n = bps == 128 ? 0 : bps == 256 ? 1 : bps == 512 ? 2 : 3;
    long tlen = (long)spt * (16 + bps);
    long total = 0x2B0 + (long)cyls * heads * tlen;
    uint8_t *d = (uint8_t *)xcalloc(total);
    long pos = 0x2B0;
    int t, s;
    memcpy(d, "TEST", 4);
    d[0x1B] = (uint8_t)media;
    for (t = 0; t < cyls * 2; t++) {
        int cyl = t / 2, head = t % 2;
        if (head >= heads) continue;
        put32le(d + 0x20 + t * 4, (unsigned long)pos);
        for (s = 1; s <= spt; s++) {
            long lba = ((long)cyl * heads + head) * spt + s - 1;
            uint8_t *h = d + pos;
            h[0] = (uint8_t)cyl;
            h[1] = (uint8_t)head;
            h[2] = (uint8_t)s;
            h[3] = (uint8_t)n;
            put16le(h + 4, spt);
            if (cyl == bad_c && head == bad_h && s == bad_r) h[8] = 0xB0;
            put16le(h + 14, bps);
            memcpy(h + 16, raw + lba * bps, (size_t)bps);
            pos += 16 + bps;
        }
    }
    put32le(d + 0x1C, (unsigned long)pos);
    *outlen = total;
    return d;
}

static void buf_add(Buf* b, void const* p, long n)
{
    if (b->n + n > b->cap) {
        b->cap = (b->n + n) * 2 + 4096;
        b->p = (uint8_t *)realloc(b->p, (size_t)b->cap);
        if (!b->p) fail("out of memory");
    }
    memcpy(b->p + b->n, p, (size_t)n);
    b->n += n;
}

static uint8_t *deflate_raw(uint8_t const* data, long len, int level, long* outlen)
{
    z_stream z;
    uint8_t *out;
    long cap = len + len / 8 + 1024;
    memset(&z, 0, sizeof z);
    if (deflateInit2(&z, level, Z_DEFLATED, -15, 8, Z_DEFAULT_STRATEGY) != Z_OK) fail("deflateInit2");
    out = (uint8_t *)xcalloc(cap);
    z.next_in = (Bytef *)data;
    z.avail_in = (uInt)len;
    z.next_out = out;
    z.avail_out = (uInt)cap;
    if (deflate(&z, Z_NO_FLUSH) != Z_OK || z.avail_in) fail("deflate");
    if (deflate(&z, Z_FINISH) != Z_STREAM_END) fail("deflate");
    *outlen = (long)z.total_out;
    deflateEnd(&z);
    return out;
}

static void write_zip(char const* name, ZipIn const* in, int n, int method, int level, int stream)
{
    Buf b = { 0, 0, 0 };
    Buf cd = { 0, 0, 0 };
    uint8_t h[46];
    unsigned flags = stream ? 0x08 : 0;
    long cdoff;
    int i;
    for (i = 0; i < n; i++) {
        unsigned long crc = crc32(0L, in[i].data, (uInt)in[i].len);
        long nl = (long)strlen(in[i].name);
        long off = b.n;
        long csize;
        uint8_t *comp = method == 8 ? deflate_raw(in[i].data, in[i].len, level, &csize) : NULL;
        if (!comp) csize = in[i].len;
        memset(h, 0, sizeof h);
        put32le(h, 0x04034B50UL);
        put16le(h + 4, 20);
        put16le(h + 6, flags);
        put16le(h + 8, (unsigned)method);
        put16le(h + 10, ZIP_TIME);
        put16le(h + 12, ZIP_DATE);
        if (!stream) {
            put32le(h + 14, crc);
            put32le(h + 18, (unsigned long)csize);
            put32le(h + 22, (unsigned long)in[i].len);
        }
        put16le(h + 26, (unsigned)nl);
        buf_add(&b, h, 30);
        buf_add(&b, in[i].name, nl);
        buf_add(&b, comp ? comp : in[i].data, csize);
        if (stream) {
            put32le(h, 0x08074B50UL);
            put32le(h + 4, crc);
            put32le(h + 8, (unsigned long)csize);
            put32le(h + 12, (unsigned long)in[i].len);
            buf_add(&b, h, 16);
        }
        free(comp);
        memset(h, 0, sizeof h);
        put32le(h, 0x02014B50UL);
        h[4] = 20;
        h[5] = 3;
        h[6] = 20;
        put16le(h + 8, flags);
        put16le(h + 10, (unsigned)method);
        put16le(h + 12, ZIP_TIME);
        put16le(h + 14, ZIP_DATE);
        put32le(h + 16, crc);
        put32le(h + 20, (unsigned long)csize);
        put32le(h + 24, (unsigned long)in[i].len);
        put16le(h + 28, (unsigned)nl);
        put32le(h + 38, 0600UL << 16);
        put32le(h + 42, (unsigned long)off);
        buf_add(&cd, h, 46);
        buf_add(&cd, in[i].name, nl);
    }
    cdoff = b.n;
    buf_add(&b, cd.p, cd.n);
    memset(h, 0, sizeof h);
    put32le(h, 0x06054B50UL);
    put16le(h + 8, (unsigned)n);
    put16le(h + 10, (unsigned)n);
    put32le(h + 12, (unsigned long)cd.n);
    put32le(h + 16, (unsigned long)cdoff);
    buf_add(&b, h, 22);
    write_file(name, b.p, b.n);
    free(b.p);
    free(cd.p);
}

static void zip_files(char const* zname, char const* const* names, int n, int method, int level, int stream)
{
    ZipIn in[4];
    int i;
    for (i = 0; i < n; i++) {
        in[i].name = names[i];
        in[i].data = read_file(names[i], &in[i].len);
    }
    write_zip(zname, in, n, method, level, stream);
    for (i = 0; i < n; i++) free((void *)in[i].data);
}

int main(int argc, char** argv)
{
    static uint8_t const readme[] = "hello from the image\r\n";
    static uint8_t const lng[] = "a file with a long name\r\n";
    static char const imi[] =
        "; test\n[imi]\nversion=1\n[source]\ntool=dskimg_r 1.0\n"
        "date=2026-11-22T12:00:00+09:00\n[geometry]\nsector_bytes=512\n"
        "sectors_per_track=18\nheads=2\ncylinders=80\n[imh]\n"
        "file=other-name.imh   ; relative to this file\nsector_bytes=512\n";
    static Geo const p144 = { 512, 1, 1, 2, 224, 2880, 0xF0, 9, 18, 2 };
    static Geo const p98 = { 1024, 1, 1, 2, 192, 1232, 0xFE, 2, 8, 2 };
    static Geo const p720 = { 512, 2, 1, 2, 112, 1440, 0xF9, 3, 9, 2 };
    static Geo const p2d = { 512, 2, 1, 2, 112, 608, 0xFD, 2, 8, 2 };
    static Geo const pf = { 512, 4, 1, 2, 512, 20000, 0xF8, 20, 63, 4 };
    static char const* const z1[] = { "fd144-bad.img", "fd144-bad.imh" };
    static char const* const z2[] = { "imi-img.img", "other-name.imh", "imi-img.imi" };
    static char const* const z3[] = { "pc98_2hd.img" };
    static char const* const z4[] = { "fd720.d77" };
    uint8_t *big = pattern(40000, 1);
    uint8_t *xdat = pattern(1500, 9);
    uint8_t *inner = (uint8_t *)xcalloc(600);
    Node deep[1], sub[2], root[5], jp[1];
    Vol v, v2, v98, v720, v2d, vf, vjp;
    uint8_t *raw, *raw98, *raw720, *raw2d, *part, *hdd, *d;
    unsigned bigc;
    long lba3, lba98, t98, lba2d, t2d, dl, bad[2];
    char *s;
    char hint[64];
    int i;

    for (i = 0; i < 50; i++) memcpy(inner + i * 12, "inner file\r\n", 12);
    memset(deep, 0, sizeof deep);
    memset(sub, 0, sizeof sub);
    memset(root, 0, sizeof root);
    deep[0].name = "X.DAT"; deep[0].data = xdat; deep[0].len = 1500;
    sub[0].name = "INNER.TXT"; sub[0].data = inner; sub[0].len = 600;
    sub[1].name = "DEEP"; sub[1].kids = deep; sub[1].nkids = 1;
    root[0].name = "README.TXT"; root[0].data = readme; root[0].len = (long)sizeof readme - 1;
    root[1].name = "BIG.BIN"; root[1].data = big; root[1].len = 40000;
    root[2].name = "SUB"; root[2].kids = sub; root[2].nkids = 2;
    root[3].name = "ZERO.TXT"; root[3].data = readme; root[3].len = 0;
    root[4].name = "LONGFI~1.TXT"; root[4].lname = "Long File Name.txt";
    root[4].data = lng; root[4].len = (long)sizeof lng - 1;

    snprintf(g_out, sizeof g_out, "%s", argc > 1 ? argv[1] : "build/fx");
    mkdir_p(g_out);
    write_file("expected/README.TXT", readme, root[0].len);
    write_file("expected/BIG.BIN", big, 40000);
    write_file("expected/SUB/INNER.TXT", inner, 600);
    write_file("expected/SUB/DEEP/X.DAT", xdat, 1500);
    write_file("expected/ZERO.TXT", readme, 0);
    write_file("expected/Long File Name.txt", lng, root[4].len);

    vol_init(&v, &p144, 12, 1, 0);
    raw = vol_build(&v, root, 5);
    bigc = root[1].clu;
    write_file("fd144.img", raw, vol_size(&v));
    lba3 = lba_of_cluster(&v, bigc + 3);

    write_file("fd144-bad.img", raw, vol_size(&v));
    s = imh_text(18, &lba3, 1, 160); write_str("fd144-bad.imh", s); free(s);
    write_file("fd144-fatbad.img", raw, vol_size(&v));
    bad[0] = 1; bad[1] = 10;
    s = imh_text(18, bad, 2, 160); write_str("fd144-fatbad.imh", s); free(s);
    write_file("fd144-fat1bad.img", raw, vol_size(&v));
    s = imh_text(18, bad, 1, 160); write_str("fd144-fat1bad.imh", s); free(s);
    write_file("fd144-dirbad.img", raw, vol_size(&v));
    bad[0] = 19;
    s = imh_text(18, bad, 1, 160); write_str("fd144-dirbad.imh", s); free(s);
    s = imh_text(18, &lba3, 1, 160); write_str("other-name.imh", s); free(s);

    vol_init(&v2, &p144, 12, 1, 0);
    d = vol_build(&v2, root, 5);
    fat_entry_set(d + 512, 12, bigc + 1, 0xFFF);
    memcpy(d + (1 + 9) * 512, d + 512, 9 * 512);
    write_file("fd144-chain.img", d, vol_size(&v2));

    vol_init(&v98, &p98, 12, 0, 0);
    raw98 = vol_build(&v98, root, 5);
    write_file("pc98_2hd.img", raw98, vol_size(&v98));
    lba98 = lba_of_cluster(&v98, root[1].clu + 2);
    t98 = lba98 / 8;
    d = to_d88(raw98, 1024, 8, 2, 77, -1, -1, -1, 0x20, &dl);
    write_file("pc98_2hd.d88", d, dl);
    free(d);
    d = to_d88(raw98, 1024, 8, 2, 77, (int)(t98 / 2), (int)(t98 % 2), (int)(lba98 % 8 + 1), 0x20, &dl);
    write_file("pc98_2hd-bad.d88", d, dl);
    free(d);

    vol_init(&v720, &p720, 12, 1, 0);
    raw720 = vol_build(&v720, root, 5);
    d = to_d88(raw720, 512, 9, 2, 80, -1, -1, -1, 0x10, &dl);
    write_file("fd720.d77", d, dl);
    free(d);
    write_file("fd720.img", raw720, vol_size(&v720));
    d = to_d88(raw720, 1024, 9, 2, 40, -1, -1, -1, 0x10, &dl);
    write_file("fd720-1024.d77", d, dl);
    free(d);

    vol_init(&v2d, &p2d, 12, 1, 0);
    raw2d = vol_build(&v2d, root, 5);
    write_file("fd2d256.img", raw2d, vol_size(&v2d));
    d = to_d88(raw2d, 256, 16, 2, 38, -1, -1, -1, 0x00, &dl);
    write_file("fd2d256.d77", d, dl);
    free(d);
    lba2d = lba_of_cluster(&v2d, root[1].clu + 3);
    t2d = lba2d / 8;
    d = to_d88(raw2d, 256, 16, 2, 38, (int)(t2d / 2), (int)(t2d % 2), (int)(lba2d % 8 * 2 + 2), 0x00, &dl);
    write_file("fd2d256-bad.d77", d, dl);
    free(d);

    vol_init(&vf, &pf, 16, 1, 63);
    part = vol_build(&vf, root, 5);
    hdd = (uint8_t *)xcalloc(63 * 512 + vol_size(&vf));
    hdd[446] = 0x80;
    hdd[446 + 4] = 0x04;
    put32le(hdd + 446 + 8, 63);
    put32le(hdd + 446 + 12, 20000);
    hdd[510] = 0x55;
    hdd[511] = 0xAA;
    memcpy(hdd + 63 * 512, part, (size_t)vol_size(&vf));
    write_file("hdd.img", hdd, 63 * 512 + vol_size(&vf));
    write_file("imi-img.img", raw, vol_size(&v));
    write_str("imi-img.imi", imi);
    write_file("imi-hdd.img", hdd, 63 * 512 + vol_size(&vf));
    snprintf(hint, sizeof hint, "[volume]\noffset=%d\n", 63 * 512);
    write_str("imi-hdd.imi", hint);
    write_file("imi-hdd0.img", hdd, 63 * 512 + vol_size(&vf));
    write_str("imi-hdd0.imi", "[volume]\noffset=0\n");

    memset(jp, 0, sizeof jp);
    jp[0].name = "NIHONG~1.TXT";
    jp[0].lname = "\xE6\x97\xA5\xE6\x9C\xAC\xE8\xAA\x9E\xE3\x81\xAE"
                  "\xE9\x95\xB7\xE3\x81\x84\xE5\x90\x8D\xE5\x89\x8D.txt";
    jp[0].data = readme;
    jp[0].len = root[0].len;
    vol_init(&vjp, &p144, 12, 1, 0);
    write_file("lfnjp.img", vol_build(&vjp, jp, 1), vol_size(&vjp));

    zip_files("fd144-bad.zip", z1, 2, 8, Z_DEFAULT_COMPRESSION, 0);
    zip_files("imi-img.zip", z2, 3, 0, 0, 0);
    zip_files("stream.zip", z3, 1, 8, Z_DEFAULT_COMPRESSION, 1);
    zip_files("clean.zip", z4, 1, 8, 9, 0);
    printf("fixtures in %s\n", g_out);
    return 0;
}
