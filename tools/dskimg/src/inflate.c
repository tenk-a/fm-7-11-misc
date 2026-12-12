#include <stdio.h>
#include <string.h>
#include <setjmp.h>
#include <stdint.h>
#include "dsk.h"

static uint16_t const lbase[29] = {3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258};
static const uint8_t  lext[29]  = {0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0};
static uint16_t const dbase[30] = {1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577};
static const uint8_t  dext[30]  = {0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13};

/* ---- inflate ---- */

#define WIN 32768U

typedef struct Huff { uint16_t count[16]; uint16_t symbol[288]; } Huff;

static FILE *i_fp;
static SinkFn i_fn;
static void *i_ud;
static uint32_t i_bits;
static int i_nbits;
static uint8_t far* i_win;
static unsigned i_wsize;
static uint8_t i_bb[512];
static unsigned i_wpos;
static uint32_t i_total;
static jmp_buf i_jb;

static int getbits(int n)
{
    int v;
    while (i_nbits < n) {
        int c = getc(i_fp);
        if (c == EOF) longjmp(i_jb, 1);
        i_bits |= (uint32_t)c << i_nbits;
        i_nbits += 8;
    }
    v = (int)(i_bits & ((1UL << n) - 1));
    i_bits >>= n;
    i_nbits -= n;
    return v;
}

static void sink(unsigned n)
{
    unsigned o, k;
    for (o = 0; o < n; o += k) {
        k = n - o > sizeof(i_bb) ? (unsigned)sizeof(i_bb) : n - o;
        _fmemcpy(i_bb, i_win + o, k);
        i_fn(i_ud, i_bb, k);
    }
}

static void outb(uint8_t b)
{
    i_win[i_wpos++] = b;
    ++i_total;
    if (i_wpos == i_wsize) { sink(i_wsize); i_wpos = 0; }
}

static int construct(Huff *h, uint8_t const* len, int n)
{
    int l, sym, left;
    uint16_t offs[16];
    for (l = 0; l < 16; ++l) h->count[l] = 0;
    for (sym = 0; sym < n; ++sym) h->count[len[sym]]++;
    if (h->count[0] == n) return 0;
    left = 1;
    for (l = 1; l < 16; ++l) { left <<= 1; left -= h->count[l]; if (left < 0) return left; }
    offs[1] = 0;
    for (l = 1; l < 15; ++l) offs[l + 1] = offs[l] + h->count[l];
    for (sym = 0; sym < n; ++sym)
        if (len[sym]) h->symbol[offs[len[sym]]++] = (uint16_t)sym;
    return left;
}

static int decode(Huff const* h)
{
    int code = 0, first = 0, index = 0, l;
    for (l = 1; l < 16; ++l) {
        int cnt;
        code |= getbits(1);
        cnt = h->count[l];
        if (code - cnt < first) return h->symbol[index + (code - first)];
        index += cnt; first += cnt; first <<= 1; code <<= 1;
    }
    longjmp(i_jb, 2);
    return -1;
}

static void codes(Huff const* lc, Huff const* dc)
{
    for (;;) {
        int s = decode(lc);
        if (s < 256) outb((uint8_t)s);
        else if (s == 256) return;
        else {
            int len, dist, k;
            s -= 257;
            if (s >= 29) longjmp(i_jb, 3);
            len = lbase[s] + getbits(lext[s]);
            s = decode(dc);
            if (s >= 30) longjmp(i_jb, 3);
            dist = dbase[s] + getbits(dext[s]);
            if ((uint32_t)dist > i_total) longjmp(i_jb, 4);
            if ((unsigned)dist > i_wsize) longjmp(i_jb, 6);
            for (k = 0; k < len; ++k)
                outb(i_win[(i_wpos - (unsigned)dist) & (i_wsize - 1)]);
        }
    }
}

static uint8_t const clorder[19] = {16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15};

static void do_block(int type)
{
    static Huff lc, dc;
    uint8_t lens[320];
    int i;
    if (type == 1) {
        for (i = 0; i < 144; ++i) lens[i] = 8;
        for (; i < 256; ++i) lens[i] = 9;
        for (; i < 280; ++i) lens[i] = 7;
        for (; i < 288; ++i) lens[i] = 8;
        construct(&lc, lens, 288);
        for (i = 0; i < 30; ++i) lens[i] = 5;
        construct(&dc, lens, 30);
    } else {
        int nlen = getbits(5) + 257, ndist = getbits(5) + 1, ncode = getbits(4) + 4, idx;
        uint8_t dl[30];
        if (nlen > 286 || ndist > 30) longjmp(i_jb, 5);
        for (i = 0; i < 19; ++i) lens[i] = 0;
        for (i = 0; i < ncode; ++i) lens[clorder[i]] = (uint8_t)getbits(3);
        if (construct(&lc, lens, 19) != 0) longjmp(i_jb, 5);
        idx = 0;
        while (idx < nlen + ndist) {
            int s = decode(&lc);
            if (s < 16) lens[idx++] = (uint8_t)s;
            else {
                int len = 0, rep;
                if (s == 16) {
                    if (idx == 0) longjmp(i_jb, 5);
                    len = lens[idx - 1];
                    rep = 3 + getbits(2);
                } else if (s == 17) rep = 3 + getbits(3);
                else rep = 11 + getbits(7);
                if (idx + rep > nlen + ndist) longjmp(i_jb, 5);
                while (rep--) lens[idx++] = (uint8_t)len;
            }
        }
        memcpy(dl, lens + nlen, ndist);
        if (construct(&lc, lens, nlen) < 0) longjmp(i_jb, 5);
        if (construct(&dc, dl, ndist) < 0) longjmp(i_jb, 5);
    }
    codes(&lc, &dc);
}

int inflate_stream(FILE *fp, SinkFn fn, void *ud)
{
    int last;
    i_fp = fp; i_fn = fn; i_ud = ud;
    i_bits = 0; i_nbits = 0; i_wpos = 0; i_total = 0;
    if (!i_win) {
        for (i_wsize = WIN; i_wsize >= 4096U; i_wsize >>= 1)
            if ((i_win = (uint8_t far*)_fmalloc(i_wsize)) != 0) break;
    }
    if (!i_win) return -2;
    switch (setjmp(i_jb)) {
    case 0:
        break;
    case 6:
        return -2;
    default:
        return -1;
    }
    do {
        int type;
        last = getbits(1);
        type = getbits(2);
        if (type == 0) {
            unsigned len, nlen;
            i_bits = 0; i_nbits = 0;
            len = (unsigned)(getc(fp) & 0xff); len |= (unsigned)(getc(fp) & 0xff) << 8;
            nlen = (unsigned)(getc(fp) & 0xff); nlen |= (unsigned)(getc(fp) & 0xff) << 8;
            if ((len ^ 0xffffU) != nlen) return -1;
            while (len--) {
                int c = getc(fp);
                if (c == EOF) return -1;
                outb((uint8_t)c);
            }
        } else if (type == 1 || type == 2) {
            do_block(type);
        } else
            return -1;
    } while (!last);
    if (i_wpos) sink(i_wpos);
    return 0;
}

