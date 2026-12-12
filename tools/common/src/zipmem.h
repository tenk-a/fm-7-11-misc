/* zipmem.h - die(), le16/le32, slurp(), inflate and zip reader (shared). */
#ifndef ZIPMEM_H
#define ZIPMEM_H
#ifndef PROG_NAME
#define PROG_NAME "tool"
#endif

static void die(const char *fmt, ...)
{
    va_list ap;
    fprintf(stderr, PROG_NAME ": ");
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
    exit(1);
}

static uint32_t le16(const uint8_t *p) { return p[0] | (uint32_t)p[1] << 8; }
static uint32_t le32(const uint8_t *p) { return p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24; }

static uint8_t *slurp(const char *fname, size_t *len)
{
    FILE *f = fopen(fname, "rb");
    uint8_t *b = NULL;
    size_t n = 0, cap = 0, got;
    if (!f) return NULL;
    for (;;) {
        if (n + 4097 > cap) { cap = cap ? cap * 2 : 8192; b = (uint8_t *)realloc(b, cap); }
        got = fread(b + n, 1, 4096, f);
        n += got;
        if (got < 4096) break;
    }
    fclose(f);
    b[n] = 0;
    *len = n;
    return b;
}

#define MAXBITS 15
typedef struct { uint16_t count[MAXBITS + 1]; uint16_t symbol[288]; } Huff;
typedef struct { const uint8_t *in; size_t inlen, incnt; uint8_t *out; size_t outlen, outcnt; long bitbuf; int bitcnt; int err; } IS;

static int ibits(IS *s, int need)
{
    long val = s->bitbuf;
    while (s->bitcnt < need) {
        if (s->incnt == s->inlen) { s->err = 1; return 0; }
        val |= (long)s->in[s->incnt++] << s->bitcnt;
        s->bitcnt += 8;
    }
    s->bitbuf = val >> need;
    s->bitcnt -= need;
    return (int)(val & ((1L << need) - 1));
}

static int idecode(IS *s, const Huff *h)
{
    int len, code = 0, first = 0, count, index = 0;
    for (len = 1; len <= MAXBITS; len++) {
        code |= ibits(s, 1);
        if (s->err) return -1;
        count = h->count[len];
        if (code - count < first) return h->symbol[index + (code - first)];
        index += count;
        first += count;
        first <<= 1;
        code <<= 1;
    }
    return -1;
}

static int iconstruct(Huff *h, const short *length, int n)
{
    int symbol, len, left;
    short offs[MAXBITS + 1];
    for (len = 0; len <= MAXBITS; len++) h->count[len] = 0;
    for (symbol = 0; symbol < n; symbol++) h->count[length[symbol]]++;
    if (h->count[0] == n) return 0;
    left = 1;
    for (len = 1; len <= MAXBITS; len++) {
        left <<= 1;
        left -= h->count[len];
        if (left < 0) return left;
    }
    offs[1] = 0;
    for (len = 1; len < MAXBITS; len++) offs[len + 1] = (short)(offs[len] + h->count[len]);
    for (symbol = 0; symbol < n; symbol++)
        if (length[symbol] != 0) h->symbol[offs[length[symbol]]++] = (uint16_t)symbol;
    return left;
}

static int icodes(IS *s, const Huff *lc, const Huff *dc)
{
    static const short lens[29] = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 };
    static const short lext[29] = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 };
    static const short dists[30] = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 };
    static const short dext[30] = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 };
    int symbol, len;
    size_t dist;
    do {
        symbol = idecode(s, lc);
        if (symbol < 0) return -1;
        if (symbol < 256) {
            if (s->outcnt == s->outlen) return 1;
            s->out[s->outcnt++] = (uint8_t)symbol;
        } else if (symbol > 256) {
            symbol -= 257;
            if (symbol >= 29) return -1;
            len = lens[symbol] + ibits(s, lext[symbol]);
            symbol = idecode(s, dc);
            if (symbol < 0 || symbol >= 30) return -1;
            dist = (size_t)dists[symbol] + (size_t)ibits(s, dext[symbol]);
            if (s->err || dist > s->outcnt) return -1;
            if (s->outcnt + (size_t)len > s->outlen) return 1;
            while (len--) { s->out[s->outcnt] = s->out[s->outcnt - dist]; s->outcnt++; }
        }
    } while (symbol != 256);
    return 0;
}

static int inflate_mem(const uint8_t *in, size_t inlen, uint8_t *out, size_t outlen)
{
    static const short order[19] = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 };
    IS s;
    int last, type, err = 0;
    s.in = in; s.inlen = inlen; s.incnt = 0; s.out = out; s.outlen = outlen; s.outcnt = 0; s.bitbuf = 0; s.bitcnt = 0; s.err = 0;
    do {
        last = ibits(&s, 1);
        type = ibits(&s, 2);
        if (s.err) return -1;
        if (type == 0) {
            unsigned len, nlen;
            s.bitbuf = 0; s.bitcnt = 0;
            if (s.incnt + 4 > s.inlen) return -1;
            len = s.in[s.incnt] | (unsigned)s.in[s.incnt + 1] << 8;
            nlen = s.in[s.incnt + 2] | (unsigned)s.in[s.incnt + 3] << 8;
            s.incnt += 4;
            if (len != (~nlen & 0xFFFF)) return -1;
            if (s.incnt + len > s.inlen || s.outcnt + len > s.outlen) return -1;
            memcpy(s.out + s.outcnt, s.in + s.incnt, len);
            s.incnt += len; s.outcnt += len;
        } else if (type == 1 || type == 2) {
            static Huff lc, dc;
            short lengths[320];
            int sym;
            if (type == 1) {
                for (sym = 0; sym < 144; sym++) lengths[sym] = 8;
                for (; sym < 256; sym++) lengths[sym] = 9;
                for (; sym < 280; sym++) lengths[sym] = 7;
                for (; sym < 288; sym++) lengths[sym] = 8;
                iconstruct(&lc, lengths, 288);
                for (sym = 0; sym < 30; sym++) lengths[sym] = 5;
                iconstruct(&dc, lengths, 30);
            } else {
                int nlen = ibits(&s, 5) + 257, ndist = ibits(&s, 5) + 1, ncode = ibits(&s, 4) + 4, idx = 0;
                if (s.err || nlen > 286 || ndist > 30) return -1;
                for (idx = 0; idx < ncode; idx++) lengths[order[idx]] = (short)ibits(&s, 3);
                for (; idx < 19; idx++) lengths[order[idx]] = 0;
                if (iconstruct(&lc, lengths, 19) != 0) return -1;
                idx = 0;
                while (idx < nlen + ndist) {
                    int symbol = idecode(&s, &lc), len = 0, rep;
                    if (symbol < 0) return -1;
                    if (symbol < 16) {
                        lengths[idx++] = (short)symbol;
                    } else {
                        if (symbol == 16) {
                            if (idx == 0) return -1;
                            len = lengths[idx - 1];
                            rep = 3 + ibits(&s, 2);
                        } else if (symbol == 17) {
                            rep = 3 + ibits(&s, 3);
                        } else {
                            rep = 11 + ibits(&s, 7);
                        }
                        if (idx + rep > nlen + ndist) return -1;
                        while (rep--) lengths[idx++] = (short)len;
                    }
                }
                if (lengths[256] == 0) return -1;
                err = iconstruct(&lc, lengths, nlen);
                if (err && (err < 0 || nlen != lc.count[0] + lc.count[1])) return -1;
                err = iconstruct(&dc, lengths + nlen, ndist);
                if (err && (err < 0 || ndist != dc.count[0] + dc.count[1])) return -1;
            }
            err = icodes(&s, &lc, &dc);
            if (err) return -1;
        } else {
            return -1;
        }
        if (s.err) return -1;
    } while (!last);
    return (int)(s.outcnt == outlen ? 0 : -2);
}

typedef struct { char name[300]; uint32_t method, csize, usize, off; } ZEnt;
static ZEnt     z_ent[256];
static int      z_n;
static uint8_t *z_buf;
static size_t   z_len;
static uint8_t *z_imh;
static size_t   z_imh_len;

static int zip_is(const char *path, const uint8_t *head, size_t n)
{
    const char *dot = strrchr(path, '.');
    if (n >= 4 && head[0] == 'P' && head[1] == 'K' && (head[2] == 3 || head[2] == 5)) return 1;
    return dot && !strcmp(dot, ".zip");
}

static int zip_open(const char *path)
{
    size_t i, p;
    uint32_t cd, ncd;
    z_buf = slurp(path, &z_len);
    if (!z_buf) die("can't open: %s", path);
    if (z_len < 22) die("%s: not a zip file", path);
    for (i = z_len - 22 + 1; i-- > 0 && z_len - i < 65536 + 22;)
        if (le32(z_buf + i) == 0x06054b50UL) break;
    if (le32(z_buf + i) != 0x06054b50UL) die("%s: no zip central directory", path);
    ncd = le16(z_buf + i + 10);
    cd = le32(z_buf + i + 16);
    p = cd;
    for (; ncd && z_n < 256; ncd--) {
        uint32_t nl, xl, cl;
        ZEnt *e = &z_ent[z_n];
        if (p + 46 > z_len || le32(z_buf + p) != 0x02014b50UL) break;
        e->method = le16(z_buf + p + 10);
        e->csize = le32(z_buf + p + 20);
        e->usize = le32(z_buf + p + 24);
        nl = le16(z_buf + p + 28); xl = le16(z_buf + p + 30); cl = le16(z_buf + p + 32);
        e->off = le32(z_buf + p + 42);
        if (p + 46 + nl > z_len) break;
        if (nl >= sizeof e->name) nl = sizeof e->name - 1;
        memcpy(e->name, z_buf + p + 46, nl);
        e->name[nl] = 0;
        p += 46 + (size_t)nl + xl + cl;
        z_n++;
    }
    return z_n;
}

static uint8_t *zip_get(const ZEnt *e, size_t *len)
{
    uint8_t *out;
    size_t dpos;
    if ((size_t)e->off + 30 > z_len || le32(z_buf + e->off) != 0x04034b50UL) die("zip: bad local header of %s", e->name);
    dpos = (size_t)e->off + 30 + le16(z_buf + e->off + 26) + le16(z_buf + e->off + 28);
    if (dpos + e->csize > z_len) die("zip: %s is cut", e->name);
    out = (uint8_t *)malloc((size_t)e->usize + 1);
    if (e->method == 0) {
        if (e->csize != e->usize) die("zip: bad stored size of %s", e->name);
        memcpy(out, z_buf + dpos, e->usize);
    } else if (e->method == 8) {
        if (inflate_mem(z_buf + dpos, e->csize, out, e->usize) != 0) die("zip: can't inflate %s", e->name);
    } else {
        die("zip: %s uses the compression method %u (only stored and deflate)", e->name, e->method);
    }
    out[e->usize] = 0;
    *len = e->usize;
    return out;
}

#endif
