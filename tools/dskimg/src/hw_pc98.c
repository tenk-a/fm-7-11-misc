#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include <i86.h>
#include <malloc.h>
#include <stdint.h>
#include "dsk.h"

int hw_status;

int hw_write_ok(Geo const* g)
{
    (void)g;
    return 1;
}
static int da_dstep;
static int da_dstep_on;
void hw_set_dstep(int on) { da_dstep = on; }

extern unsigned bios1b(unsigned ax, unsigned bx, unsigned cx, unsigned dx, void far *buf);
#pragma aux bios1b = \
    "push bp" \
    "mov bp,di" \
    "int 1bh" \
    "pop bp" \
    "mov al,ah" \
    "xor ah,ah" \
    parm [ax] [bx] [cx] [dx] [es di] \
    value [ax] \
    modify [bx cx dx];

static int da_type;
static int da_unit;
static int da_force = -1;

void hw_set_da(int da) { da_force = da; }

static void select_geo(Geo const* g)
{
    da_dstep_on = da_dstep || g->cyl <= 42;
    if (da_force >= 0) { da_type = da_force & 0xf0; da_unit = da_force & 0x0f; return; }
    if (g->spt * g->ss >= 6000)
        da_type = (g->spt == 18 && g->ss == 512) ? 0x30 : 0x90;
    else
        da_type = 0x10;
}

static int dos_da(int letter)
{
    uint8_t far* tbl = (uint8_t far*)MK_FP(0x0060, 0x006C);
    uint8_t far* ext = (uint8_t far*)MK_FP(0x0060, 0x2C86);
    int i;
    if (letter < 16) return tbl[letter];
    if (letter > 25) return 0;
    for (i = 0; i < 16; ++i)
        if (ext[i * 2 + 1] != tbl[i]) return 0;
    return ext[letter * 2 + 1];
}

int hw_drive_unit(int letter)
{
    int i, da = dos_da(letter);
    if ((da & 0x10) && (da & 0x0f) < 4) return da & 0x0f;
    for (i = 0; i < 16; ++i) {
        da = dos_da(i);
        if ((da & 0x10) && (da & 0x0f) < 4) return -1;
    }
    return letter < 4 ? letter : -1;
}

static int drv_unit(char const* drv)
{
    int n = hw_drive_unit(tolower((uint8_t)drv[0]) - 'a');
    return n < 0 ? 0 : n;
}

int hw_open(char const* drv, Geo const* want)
{
    da_unit = drv_unit(drv);
    if (want) select_geo(want);
    printf("drive %c: DA/UA %02X (DOS %02X)\n", toupper((uint8_t)drv[0]), da_type | da_unit, dos_da(tolower((uint8_t)drv[0]) - 97));
    return 0;
}

void hw_close(void) {}

int hw_select(char const* drv)
{
    da_unit = drv_unit(drv);
    return 0;
}

int hw_default_boot(Geo const* g)
{
    (void)g;
    return 0;
}


static int io(int ah, int c, int h, int r, int ss, void far* buf, int len)
{
    unsigned st;
    if (ss == 128) ah &= ~0x40;
    if (da_dstep_on) {
        bios1b((unsigned)(((ah & 0x40) | 0x1A) << 8 | (da_type | da_unit)), 0,
               (unsigned)((ss_to_n(ss) << 8) | (c * 2)), (unsigned)(h << 8), (void far *)0);
        ah &= ~0x10;
    }
    st = bios1b((unsigned)((ah << 8) | (da_type | da_unit)), (unsigned)len,
                         (unsigned)((ss_to_n(ss) << 8) | c), (unsigned)((h << 8) | r), buf);
    hw_status = (int)st;
    return (int)st;
}

int hw_read(int c, int h, int r, int ss, void *buf)  { return io(0x56, c, h, r, ss, buf, ss); }
int hw_write(int c, int h, int r, int ss, void const* buf) { return io(0x55, c, h, r, ss, (void *)buf, ss); }

int hw_probe_boot(Geo const* g)
{
    uint8_t* buf;
    int n;
    if (g->spt * g->ss < 6000) return 0;
    buf = dsk_trkbuf(1024);
    if (!buf) return 0;
    n = geo_probe_boot(g, buf);
    dsk_trkfree(buf);
    return n < 0 ? 0 : n;
}

int hw_wprot(void)
{
    unsigned st = bios1b((unsigned)((0x04 << 8) | (da_type | da_unit)), 0, 0, 0, (void far *)0);
    return (st & 0xF0) == 0x10 || (st & 0xF0) == 0x70;
}

static uint8_t far* trkbuf;

static int dma_ok(uint8_t far* p, unsigned n)
{
    return p && ((((uint32_t)FP_SEG(p) << 4) + FP_OFF(p)) & 0xFFFFUL) + n <= 0x10000UL;
}

static uint8_t far* dma_buf(uint32_t len)
{
    uint8_t far* p;
    uint8_t far* q;
    (void)len;
    if (trkbuf) return trkbuf;
    p = (uint8_t far*)_fmalloc(TRK_MAX);
    if (dma_ok(p, TRK_MAX)) return trkbuf = p;
    q = (uint8_t far*)_fmalloc(TRK_MAX);
    if (p) _ffree(p);
    if (dma_ok(q, TRK_MAX)) return trkbuf = q;
    if (q) _ffree(q);
    p = (uint8_t far*)_fmalloc(2 * TRK_MAX);
    if (p && !dma_ok(p, TRK_MAX)) p += (unsigned)(0x10000UL - ((((uint32_t)FP_SEG(p) << 4) + FP_OFF(p)) & 0xFFFFUL));
    return trkbuf = p;
}

static void recal(void)
{
    bios1b((unsigned)((0x07 << 8) | (da_type | da_unit)), 0, 0, 0, (void far *)0);
}

static int io_trk(int ah, int c, int h, int first, int nsec, int ss, void *buf, int writing)
{
    uint8_t far* dma;
    int len = nsec * ss, st;
    if (dsk_slow || nsec < 2 || len > TRK_MAX || ss == 128) return -1;
    dma = (uint8_t far*)buf;
    if (!dma_ok(dma, (unsigned)len)) dma = dma_buf((uint32_t)len);
    if (!dma) return -1;
    if (writing && dma != (uint8_t far*)buf) _fmemcpy(dma, buf, (size_t)len);
    st = io(ah, c, h, first, ss, dma, len);
    if (st) {
        recal();
        return st;
    }
    if (!writing && dma != (uint8_t far*)buf) _fmemcpy(buf, dma, (size_t)len);
    return 0;
}

int hw_read_trk(int c, int h, int first, int nsec, int ss, void *buf)
{
    return io_trk(0x56, c, h, first, nsec, ss, buf, 0);
}

int hw_write_trk(int c, int h, int first, int nsec, int ss, void const* buf)
{
    return io_trk(0x55, c, h, first, nsec, ss, (void *)buf, 1);
}

int hw_format(int c, int h, int nsec, uint8_t const* ids, int ss)
{
    unsigned st = 0;
    int tries;
    if (da_dstep_on) c *= 2;
    hw_status0 = -1;
    for (tries = 0; tries < 3; ++tries) {
        if (tries) recal();
        st = bios1b((unsigned)(((ss == 128 ? 0x1D : 0x5D) << 8) | (da_type | da_unit)), (unsigned)(nsec * 4),
                             (unsigned)((ss_to_n(ss) << 8) | c), (unsigned)((h << 8) | 0xE5), (void *)ids);
        if (!st) return 0;
        if (hw_status0 < 0) hw_status0 = (int)st;
    }
    hw_status = (int)st;
    return (int)st;
}

int hw_fmt_prep(void)
{
    return 0;
}

int hw_probe(Geo *g)
{
    static struct { int cyl, spt, ss; } const cand[] = {
        {77, 8, 1024}, {77, 26, 256}, {80, 18, 512}, {80, 15, 512}, {77, 15, 512},
        {80, 16, 256}, {80, 9, 512}, {40, 16, 256}, {40, 9, 512}
    };
    uint8_t* buf = dsk_trkbuf(1024);
    int i, rc = -1;
    if (!buf) return -1;
    for (i = 0; rc && i < (int)(sizeof(cand) / sizeof(cand[0])); ++i) {
        g->cyl = cand[i].cyl; g->spt = cand[i].spt; g->ss = cand[i].ss;
        select_geo(g);
        if (geo_probe(g, buf) == 0) rc = 0;
    }
    dsk_trkfree(buf);
    return rc;
}

int hw_drive_kind(void)
{
    return 0;
}
