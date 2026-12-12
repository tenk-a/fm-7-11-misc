/* deflate (fixed Huffman, single hash probe) tuned for 16-bit CPUs */
#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include "dsk.h"

#define WINSZ 4096
#define CHUNK 4096
#define MAXM  258
#define OUTSZ 512

static SinkFn   s_fn;
static void    *s_ud;
static uint16_t s_bits;
static int      s_nbits;
static uint8_t  *s_out;
static unsigned s_outn;
static uint16_t s_base;
static unsigned s_hist;
static uint8_t *s_buf;
static uint16_t *s_head;
static uint16_t *s_lcode;
static uint8_t  *s_llen;
static uint8_t  *s_lsym;
static uint8_t *s_dsym;
static uint8_t  *s_drev;
static int      s_init;
static uint16_t *s_crc_lo, *s_crc_hi;

static uint16_t const lbase[29] = {3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258};
static uint8_t  const lext[29]  = {0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0};
static uint16_t const dbase[30] = {1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577};
static uint8_t  const dext[30]  = {0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13};

static unsigned rev_bits(unsigned code, int n)
{
    unsigned r = 0;
    int i;
    for (i = 0; i < n; ++i) {
        r = (r << 1) | (code & 1);
        code >>= 1;
    }
    return r;
}

static void init_tables(void)
{
    unsigned s, v;
    int i, n;
    for (s = 0; s < 286; ++s) {
        if (s < 144)      { v = 0x30 + s;          n = 8; }
        else if (s < 256) { v = 0x190 + s - 144;   n = 9; }
        else if (s < 280) { v = s - 256;           n = 7; }
        else              { v = 0xC0 + s - 280;    n = 8; }
        s_lcode[s] = (uint16_t)rev_bits(v, n);
        s_llen[s] = (uint8_t)n;
    }
    for (v = 3; v <= MAXM; ++v) {
        for (i = 28; lbase[i] > v; --i) ;
        s_lsym[v] = (uint8_t)i;
    }
    for (v = 1; v < WINSZ; ++v) {
        for (i = 29; dbase[i] > v; --i) ;
        s_dsym[v] = (uint8_t)i;
    }
    for (i = 0; i < 30; ++i)
        s_drev[i] = (uint8_t)rev_bits((unsigned)i, 5);
    s_init = 1;
}

static void flush_out(void)
{
    if (s_outn) {
        s_fn(s_ud, s_out, s_outn);
        s_outn = 0;
    }
}

static void put_bits(unsigned v, int n)
{
    s_bits |= (uint16_t)(v << s_nbits);
    s_nbits += n;
    while (s_nbits >= 8) {
        s_out[s_outn++] = (uint8_t)s_bits;
        s_bits >>= 8;
        s_nbits -= 8;
        if (s_outn == OUTSZ)
            flush_out();
    }
}

static void emit_match(unsigned len, unsigned dist)
{
    unsigned i = s_lsym[len], d = s_dsym[dist];
    put_bits(s_lcode[257 + i], s_llen[257 + i]);
    if (lext[i])
        put_bits(len - lbase[i], lext[i]);
    put_bits(s_drev[d], 5);
    if (dext[d] > 8) {
        unsigned x = dist - dbase[d];
        put_bits(x & 0xFF, 8);
        put_bits(x >> 8, dext[d] - 8);
    } else if (dext[d]) {
        put_bits(dist - dbase[d], dext[d]);
    }
}

int defl_alloc(void)
{
    if (!s_buf) {
        s_buf = (uint8_t *)malloc(WINSZ + CHUNK);
        s_head = (uint16_t *)malloc(WINSZ * sizeof(uint16_t));
        s_dsym = (uint8_t *)malloc(WINSZ);
        s_crc_lo = (uint16_t *)calloc(512 + 286, sizeof(uint16_t));
        s_out = (uint8_t *)malloc(OUTSZ + 286 + MAXM + 1 + 30);
        if (!s_buf || !s_head || !s_dsym || !s_crc_lo || !s_out) {
            free(s_buf); free(s_head); free(s_dsym); free(s_crc_lo); free(s_out);
            s_buf = 0; s_head = 0; s_dsym = 0; s_crc_lo = 0; s_out = 0;
            return -1;
        }
        s_crc_hi = s_crc_lo + 256;
        s_lcode = s_crc_lo + 512;
        s_llen = s_out + OUTSZ;
        s_lsym = s_llen + 286;
        s_drev = s_lsym + MAXM + 1;
    }
    return 0;
}

int defl_begin(SinkFn fn, void *ud)
{
    if (defl_alloc()) return -1;
    if (!s_init)
        init_tables();
    s_fn = fn;
    s_ud = ud;
    s_bits = 0;
    s_nbits = 0;
    s_outn = 0;
    s_base = 0;
    s_hist = 0;
    memset(s_head, 0xff, WINSZ * sizeof(uint16_t));
    put_bits(0, 1);
    put_bits(1, 2);
    return 0;
}

#define HASH(a, b, c) ((((unsigned)(a) << 8) ^ ((unsigned)(b) << 4) ^ (unsigned)(c)) & (WINSZ - 1))

static void push_chunk(uint8_t const* src, unsigned n)
{
    uint8_t *w = s_buf + s_hist;
    unsigned i = 0, keep;
    memcpy(w, src, n);
    while (i < n) {
        uint8_t const* p = w + i;
        unsigned left = n - i, best = 0, bd = 0;
        if (left >= 3) {
            unsigned h = HASH(p[0], p[1], p[2]);
            uint16_t cur = (uint16_t)(s_base + i);
            unsigned d = (uint16_t)(cur - s_head[h]);
            s_head[h] = cur;
            if (d && d < WINSZ && d <= s_hist + i) {
                uint8_t const* q = p - d;
                unsigned maxl = left > MAXM ? MAXM : left, l = 0;
                while (l < maxl && q[l] == p[l])
                    ++l;
                if (l >= 3) {
                    best = l;
                    bd = d;
                }
            }
        }
        if (best) {
            emit_match(best, bd);
            i += best;
        } else {
            unsigned c = *p;
            put_bits(s_lcode[c], s_llen[c]);
            ++i;
        }
    }
    keep = s_hist + n > WINSZ ? WINSZ : s_hist + n;
    memmove(s_buf, s_buf + s_hist + n - keep, keep);
    s_hist = keep;
    s_base = (uint16_t)(s_base + n);
}

void defl_push(uint8_t const* p, unsigned n)
{
    while (n) {
        unsigned c = n > CHUNK ? CHUNK : n;
        push_chunk(p, c);
        p += c;
        n -= c;
    }
}

void defl_end(void)
{
    put_bits(s_lcode[256], s_llen[256]);
    put_bits(1, 1);
    put_bits(1, 2);
    put_bits(s_lcode[256], s_llen[256]);
    if (s_nbits)
        put_bits(0, 8 - s_nbits);
    flush_out();
}


uint32_t crc32_update(uint32_t crc, uint8_t const* p, unsigned n)
{
    uint16_t lo, hi;
    if (!s_crc_lo[1]) {
        uint32_t c; int i, k;
        for (i = 0; i < 256; ++i) {
            c = (uint32_t)i;
            for (k = 0; k < 8; ++k)
                c = (c & 1) ? (c >> 1) ^ 0xEDB88320UL : c >> 1;
            s_crc_lo[i] = (uint16_t)c;
            s_crc_hi[i] = (uint16_t)(c >> 16);
        }
    }
    crc = ~crc;
    lo = (uint16_t)crc;
    hi = (uint16_t)(crc >> 16);
    while (n--) {
        unsigned x = (lo ^ *p++) & 0xff;
        lo = (uint16_t)((lo >> 8) | (hi << 8)) ^ s_crc_lo[x];
        hi = (uint16_t)((hi >> 8) ^ s_crc_hi[x]);
    }
    return ~(((uint32_t)hi << 16) | lo);
}
