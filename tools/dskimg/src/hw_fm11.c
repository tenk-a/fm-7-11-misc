#include <stdio.h>
#include <stdlib.h>
#include <signal.h>
#include <stdint.h>
#include <string.h>
#include <ctype.h>
#include <conio.h>
#include <i86.h>
#include <malloc.h>
#include <bios.h>
#include "dsk.h"

int hw_status;

#define TRK_GUARD 400000L
#define WAIT_MAX  150000L

enum {
    FDC_2HD     = 0xFD30,
    FDC_2D      = 0xFD18,
    R_CMD       = 0,
    R_TRK       = 1,
    R_SEC       = 2,
    R_DAT       = 3,
    R_SIDE      = 4,
    R_DRV       = 5,
    DMA_CLR     = 0x1C,
    DMA_MASK    = 0x1A,
    DMA_MODE    = 0x1B,
    DMA_STAT    = 0x18,
    TRK_HD      = 12800,
    TRK_FM      = 6400,
    TRK_2D      = 7200,
};

typedef struct Fdc {
    uint16_t base;
    uint8_t  addr_port;
    uint8_t  bank_port;
    uint8_t  channel;
} Fdc;

static Fdc const fdc_2hd = {FDC_2HD, 0x12, 0x21, 1};
static Fdc const fdc_2d  = {FDC_2D,  0x10, 0x20, 0};

static Fdc const* cur;
static int        force_if = -1;
static int        unit;
static int        s_tries = 3;
static int        s_saved[2] = {-1, -1};
static int        s_hooked;
static int        s_pos[2][2] = {{-1, -1}, {-1, -1}};

static int wait_fdc_n(Fdc const* f, long guard);

static void dma_off(Fdc const* f)
{
    outp(DMA_MASK, 4 | f->channel);
    (void)inp(f->base + R_DAT);
}

void hw_set_da(int da) { force_if = da; }
void hw_set_dstep(int on) { (void)on; }

int hw_write_ok(Geo const* g)
{
    (void)g;
    return 1;
}

static Fdc const* pick(Geo const* g)
{
    if (force_if == 0) return &fdc_2d;
    if (force_if == 1) return &fdc_2hd;
    return (g->cyl <= 42 && g->spt * g->ss < 6000) ? &fdc_2d : &fdc_2hd;
}

static int present(Fdc const* f)
{
    return inp(f->base + R_CMD) != 0xFF;
}

void hw_close(void)
{
    union REGS r;
    int k, u, used = 0;
    for (k = 0; k < 2; ++k) {
        Fdc const* f = k ? &fdc_2d : &fdc_2hd;
        if (s_saved[k] < 0) continue;
        used = 1;
        outp(f->base + R_CMD, 0xD0);
        wait_fdc_n(f, TRK_GUARD);
        dma_off(f);
        outp(f->base + R_DRV, (uint8_t)s_saved[k]);
        if (!k || (s_saved[k] & 0x80)) {
            outp(f->base + R_CMD, 0x0A);
            wait_fdc_n(f, TRK_GUARD);
        }
        s_saved[k] = -1;
        for (u = 0; u < 2; ++u) s_pos[k][u] = -1;
    }
    if (!used) return;
    r.h.ah = 0;
    r.h.dl = 0;
    int86(0x13, &r, &r);
}

static void on_break(int sig)
{
    (void)sig;
    exit(1);
}

int hw_open(char const* drv, Geo const* want)
{
    if (!s_hooked) {
        s_hooked = 1;
        atexit(hw_close);
        signal(SIGINT, on_break);
        signal(SIGBREAK, on_break);
    }
    unit = (tolower((uint8_t)drv[0]) - 'a') & 1;
    if (want) {
        cur = pick(want);
        if (!present(cur)) {
            fprintf(stderr, "error: this FDC interface (%s) is not present\n", cur == &fdc_2d ? "2D" : "2HD");
            return -1;
        }
    }
    return 0;
}

int hw_select(char const* drv)
{
    unit = (tolower((uint8_t)drv[0]) - 97) & 1;
    return 0;
}

int hw_default_boot(Geo const* g)
{
    return pick(g) == &fdc_2hd ? 128 : 0;
}


static int wait_fdc_n(Fdc const* f, long guard)
{
    int quiet = 0;
    volatile int d;
    for (d = 0; d < 100; ++d) ;
    while (guard--) {
        if ((inp(f->base + R_CMD) & 1) == 0) {
            if (++quiet >= 2) return inp(f->base + R_CMD);
        } else {
            quiet = 0;
        }
    }
    outp(f->base + R_CMD, 0xD0);
    for (d = 0; d < 400; ++d) ;
    return 0x80;
}

static int wait_busy(Fdc const* f, long guard)
{
    int quiet = 0;
    volatile int d;
    for (d = 0; d < 100; ++d) ;
    while (guard--) {
        if ((inp(f->base + R_CMD) & 1) == 0) {
            if (++quiet >= 2) return inp(f->base + R_CMD) & 0xFF;
        } else {
            quiet = 0;
        }
    }
    outp(f->base + R_CMD, 0xD0);
    for (d = 0; d < 400; ++d) ;
    return 0x100 | (inp(f->base + R_CMD) & 0xFF);
}

static int wait_fdc(Fdc const* f)
{
    return wait_fdc_n(f, WAIT_MAX);
}

static uint8_t drv_val(Fdc const* f)
{
    return (uint8_t)(f == &fdc_2hd ? unit : (unit | 0x80));
}

static uint8_t side_val(Fdc const* f, int h, int ss)
{
    return (uint8_t)(h | ((f == &fdc_2hd && ss != 128) ? 0x40 : 0));
}

static int* head_pos(Fdc const* f)
{
    return &s_pos[f == &fdc_2d][unit];
}

static void seek_to(Fdc const* f, int c, int cmd)
{
    int *p = head_pos(f);
    uint8_t dv = drv_val(f);
    int *sv = &s_saved[f == &fdc_2d];
    if (*sv < 0) *sv = inp(f->base + R_DRV) & 0xC3;
    if (*p != -2 && (inp(f->base + R_DRV) & 0xC3) == dv) {
        *p = inp(f->base + R_TRK);
    } else {
        outp(f->base + R_DRV, dv);
        if (*p < 0) {
            outp(f->base + R_CMD, 0x0A);
            wait_fdc_n(f, 400000L);
            *p = 0;
        } else {
            outp(f->base + R_TRK, (uint8_t)*p);
        }
    }
    if (*p != c) {
        outp(f->base + R_DAT, (uint8_t)c);
        outp(f->base + R_CMD, (uint8_t)cmd);
        wait_fdc_n(f, 400000L);
        *p = c;
    }
}

int hw_wprot(void)
{
    Fdc const* f = cur;
    int st;
    if (!f) return 0;
    seek_to(f, 0, 0x1A);
    outp(f->base + R_DAT, (uint8_t)inp(f->base + R_TRK));
    outp(f->base + R_CMD, 0x1A);
    st = wait_fdc_n(f, 400000L);
    if (st & 0x80) return 0;
    return (st & 0x40) ? 1 : 0;
}

static uint8_t far* sbuf;
static uint8_t far* img;
static unsigned     icap;

static uint32_t phys_of(uint8_t far* p)
{
    return ((uint32_t)FP_SEG(p) << 4) + FP_OFF(p);
}

static int dma_ok(uint8_t far* p, unsigned n)
{
    return p && (phys_of(p) & 0xFFFFUL) + n <= 0x10000UL;
}

static uint8_t far* dma_alloc(unsigned n)
{
    uint8_t far* p = (uint8_t far*)_fmalloc(n);
    uint8_t far* pad;
    if (!p || dma_ok(p, n)) return p;
    _ffree(p);
    pad = (uint8_t far*)_fmalloc((unsigned)(0x10000UL - (phys_of(p) & 0xFFFFUL)));
    p = (uint8_t far*)_fmalloc(n);
    if (pad) _ffree(pad);
    if (dma_ok(p, n)) return p;
    if (p) _ffree(p);
    return 0;
}

static uint8_t far* sec_dma(void* buf, unsigned n)
{
    if (dma_ok((uint8_t far*)buf, n)) return (uint8_t far*)buf;
    if (n > 1024) return 0;
    if (dsk_dmaspare) return (uint8_t far*)dsk_dmaspare;
    if (!sbuf) sbuf = dma_alloc(1024);
    return sbuf;
}

static int sector_io(Fdc const* f, int c, int h, int r, int ss, int writing, void* buf)
{
    uint8_t far* dma = sec_dma(buf, (unsigned)ss);
    uint32_t phys;
    int tries;
    int st = 0;

    if (!dma) { hw_status = 0x100; return -1; }
    phys = phys_of(dma);
    if (writing && dma != (uint8_t far*)buf) _fmemcpy(dma, buf, ss);

    for (tries = 0; tries < s_tries; ++tries) {
        dma_off(f);
        outp(DMA_CLR, 0);
        outp(f->addr_port, (uint8_t)phys);
        outp(f->addr_port, (uint8_t)(phys >> 8));
        outp(f->addr_port + 1, (uint8_t)(ss - 1));
        outp(f->addr_port + 1, (uint8_t)((ss - 1) >> 8));
        outp(f->bank_port, (uint8_t)(phys >> 16));
        outp(DMA_MODE, (uint8_t)((writing ? 0x49 : 0x45) - (f->channel ? 0 : 1)));
        outp(DMA_MASK, f->channel);

        outp(f->base + R_SIDE, side_val(f, h, ss));
        outp(f->base + R_SEC, (uint8_t)r);
        seek_to(f, c, 0x1E);
        outp(f->base + R_CMD, (uint8_t)(writing ? 0xA0 : 0x80));
        st = wait_fdc(f);
        if ((st & 0xDE) == 0) {
            if (!writing && dma != (uint8_t far*)buf) _fmemcpy(buf, dma, ss);
            return 0;
        }
        if (tries == 1 && (st & 0x10)) *head_pos(f) = -2;
    }
    hw_status = st;
    return st ? st : 1;
}

int hw_read(int c, int h, int r, int ss, void* buf)
{
    return sector_io(cur, c, h, r, ss, 0, buf);
}

int hw_write(int c, int h, int r, int ss, void const* buf)
{
    return sector_io(cur, c, h, r, ss, 1, (void*)buf);
}

int hw_probe_boot(Geo const* g)
{
    int b = hw_default_boot(g), n;
    uint8_t* buf;
    if (!b) return 0;
    buf = dsk_trkbuf(1024);
    if (!buf) return b;
    s_tries = 1;
    n = geo_probe_boot(g, buf);
    s_tries = 3;
    dsk_trkfree(buf);
    return n < 0 ? b : n;
}

static int track_io(Fdc const* f, int c, int h, int first, int nsec, int ss, int writing, void* buf);

static int part_io(Fdc const* f, int c, int h, int first, int n, int ss, int writing, uint8_t* buf)
{
    if (n <= 0) return 0;
    if (n == 1) return sector_io(f, c, h, first, ss, writing, buf) ? 1 : 0;
    return track_io(f, c, h, first, n, ss, writing, buf) ? 1 : 0;
}

static int track_io(Fdc const* f, int c, int h, int first, int nsec, int ss, int writing, void* buf)
{
    uint32_t phys, len = (uint32_t)nsec * (uint32_t)ss;
    long g;
    int st, ended = 0, tc = 1 << f->channel;
    volatile int d;

    if (dsk_slow || nsec < 2 || len > (uint32_t)TRK_MAX) return -1;
    if (!dma_ok((uint8_t far*)buf, (unsigned)len)) {
        uint32_t room = 0x10000UL - (phys_of((uint8_t far*)buf) & 0xFFFFUL);
        int k = (int)(room / (uint32_t)ss);
        int s = (room % (uint32_t)ss) ? 1 : 0;
        uint8_t* b = (uint8_t*)buf;
        if (part_io(f, c, h, first, k, ss, writing, b)) return 1;
        if (part_io(f, c, h, first + k, s, ss, writing, b + k * ss)) return 1;
        return part_io(f, c, h, first + k + s, nsec - k - s, ss, writing, b + (k + s) * ss);
    }
    phys = phys_of((uint8_t far*)buf);

    dma_off(f);
    outp(DMA_CLR, 0);
    outp(f->addr_port, (uint8_t)phys);
    outp(f->addr_port, (uint8_t)(phys >> 8));
    outp(f->addr_port + 1, (uint8_t)(len - 1));
    outp(f->addr_port + 1, (uint8_t)((len - 1) >> 8));
    outp(f->bank_port, (uint8_t)(phys >> 16));
    outp(DMA_MODE, (uint8_t)((writing ? 0x49 : 0x45) - (f->channel ? 0 : 1)));
    outp(DMA_MASK, f->channel);

    outp(f->base + R_SIDE, side_val(f, h, ss));
    outp(f->base + R_SEC, (uint8_t)first);
    seek_to(f, c, 0x1E);
    (void)inp(DMA_STAT);
    outp(f->base + R_CMD, (uint8_t)(writing ? 0xB0 : 0x90));
    for (g = 0; g < TRK_GUARD; ++g) {
        if (inp(DMA_STAT) & tc) break;
        if (g > 300 && (inp(f->base + R_CMD) & 1) == 0) { ended = 1; break; }
    }
    if (g >= TRK_GUARD || ended) {
        outp(f->base + R_CMD, 0xD0);
        wait_fdc(f);
        dma_off(f);
        return 1;
    }
    for (d = 0; d < 400; ++d) (void)inp(f->base + R_CMD);
    st = inp(f->base + R_CMD);
    outp(f->base + R_CMD, 0xD0);
    wait_fdc(f);
    dma_off(f);
    if (st & (writing ? 0xFC : 0x9C)) return 1;
    return 0;
}

int hw_read_trk(int c, int h, int first, int nsec, int ss, void *buf)
{
    return track_io(cur, c, h, first, nsec, ss, 0, buf);
}

int hw_write_trk(int c, int h, int first, int nsec, int ss, void const* buf)
{
    return track_io(cur, c, h, first, nsec, ss, 1, (void*)buf);
}

static unsigned     ipos;

static void put(uint8_t v, unsigned n)
{
    while (n--) img[ipos++] = v;
}

int hw_fmt_prep(void)
{
    unsigned n = cur == &fdc_2hd ? TRK_HD : TRK_2D;
    if (img && icap >= n) return 0;
    if (img) _ffree(img);
    img = dma_alloc(n);
    icap = img ? n : 0;
    if (img) return 0;
    EPRINTF(stderr, "error: not enough memory to format (%u bytes)\n", n);
    return -1;
}

static int build_track(Fdc const* f, int nsec, uint8_t const* ids, int ss, unsigned* len)
{
    int i, g3;
    int hd = (f == &fdc_2hd);
    ipos = 0;
    if (hd && ss == 128) {
        put(0xFF, 40); put(0, 6); put(0xFC, 1); put(0xFF, 26);
        for (i = 0; i < nsec; ++i) {
            put(0, 6); put(0xFE, 1);
            put(ids[i * 4], 1); put(ids[i * 4 + 1], 1); put(ids[i * 4 + 2], 1); put(ids[i * 4 + 3], 1);
            put(0xF7, 1); put(0xFF, 11); put(0, 6); put(0xFB, 1); put(0xE5, 128); put(0xF7, 1); put(0xFF, 27);
        }
        *len = TRK_FM;
    } else {
        g3 = ((hd ? 10160 : 6100) - 146) / nsec - 62 - ss;
        if (g3 > (hd ? 116 : 80)) g3 = hd ? 116 : 80;
        if (hw_dbg_g3) g3 = hw_dbg_g3;
        if (g3 < 8) return -1;
        put(0x4E, 80); put(0, 12); put(0xF6, 3); put(0xFC, 1); put(0x4E, 50);
        for (i = 0; i < nsec; ++i) {
            put(0, 12); put(0xF5, 3); put(0xFE, 1);
            put(ids[i * 4], 1); put(ids[i * 4 + 1], 1); put(ids[i * 4 + 2], 1); put(ids[i * 4 + 3], 1);
            put(0xF7, 1); put(0x4E, 22); put(0, 12); put(0xF5, 3); put(0xFB, 1);
            put(0xE5, ss); put(0xF7, 1); put(0x4E, g3);
        }
        *len = hw_dbg_len ? (unsigned)hw_dbg_len : hd ? TRK_HD : TRK_2D;
    }
    if (ipos > *len) return -1;
    put((hd && ss == 128) ? 0xFF : 0x4E, *len - ipos);
    return 0;
}

int hw_format(int c, int h, int nsec, uint8_t const* ids, int ss)
{
    Fdc const* f = cur;
    uint32_t phys;
    unsigned len;
    int st = 0, tries;
    long t0, t1;
    volatile int d;

    hw_status0 = -1;
    if (hw_fmt_prep()) { hw_status = 0x100; return -1; }
    phys = phys_of(img);
    if (build_track(f, nsec, ids, ss, &len)) { hw_status = 0x100; return -1; }
    for (tries = 0; tries < 3; ++tries) {
        outp(f->base + R_SIDE, side_val(f, h, ss));
        seek_to(f, c, 0x1A);
        dma_off(f);
        outp(DMA_CLR, 0);
        outp(f->addr_port, (uint8_t)phys);
        outp(f->addr_port, (uint8_t)(phys >> 8));
        outp(f->addr_port + 1, (uint8_t)(len - 1));
        outp(f->addr_port + 1, (uint8_t)((len - 1) >> 8));
        outp(f->bank_port, (uint8_t)(phys >> 16));
        outp(DMA_MODE, (uint8_t)(0x49 - (f->channel ? 0 : 1)));
        outp(DMA_MASK, f->channel);
        _bios_timeofday(_TIME_GETCLOCK, &t0);
        outp(f->base + R_CMD, 0xF4);
        for (d = 0; d < 50; ++d) ;
        hw_early = inp(f->base + R_CMD);
        st = wait_busy(f, 400000L);
        _bios_timeofday(_TIME_GETCLOCK, &t1);
        hw_ticks = (int)(t1 - t0);
        if ((st & 0x1DC) == 0) return 0;
        if (hw_status0 < 0) hw_status0 = st;
    }
    hw_status = st;
    return st ? st : 1;
}

int hw_probe(Geo* g)
{
    static struct { int cyl, spt, ss; } const cand[] = {
        {77, 26, 256}, {77, 15, 512}, {77, 8, 1024}, {40, 16, 256}, {40, 9, 512}
    };
    uint8_t* buf = dsk_trkbuf(1024);
    int i, rc = -1;
    if (!buf) return -1;
    s_tries = 1;
    for (i = 0; rc && i < (int)(sizeof(cand) / sizeof(cand[0])); ++i) {
        g->cyl = cand[i].cyl; g->spt = cand[i].spt; g->ss = cand[i].ss;
        cur = pick(g);
        if (!present(cur)) continue;
        if (geo_probe(g, buf) == 0) rc = 0;
    }
    s_tries = 3;
    dsk_trkfree(buf);
    return rc;
}

int hw_drive_kind(void)
{
    return 0;
}
