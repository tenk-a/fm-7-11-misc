#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include <bios.h>
#include <dos.h>
#include <i86.h>
#include <stdint.h>
#include "dsk.h"

int hw_status;

int hw_write_ok(Geo const* g)
{
    (void)g;
    return 1;
}
static int p_dstep;
void hw_set_dstep(int on) { p_dstep = on; }

static int p_drv;
static int p_media_saved = -1;
static uint8_t far *p_ddpt;
static uint8_t p_save[11];
static int p_saved;
static int p_spt;
static int p_size;
static int p_probing;

static uint8_t const ddpt_param[3][11] = {
    {0xdf, 0x02, 0x25, 0x01, 0x1a, 0x1b, 0xff, 0x36, 0xf6, 0x0f, 0x08},
    {0xdf, 0x02, 0x25, 0x02, 0x0F, 0x2a, 0xff, 0x54, 0xf6, 0x0f, 0x08},
    {0xdf, 0x02, 0x25, 0x03, 0x08, 0x35, 0xff, 0x74, 0xf6, 0x0f, 0x08}
};

void hw_set_da(int da) { p_drv = da; }

static void ddpt_set(Geo const* g)
{
    int k = g->ss == 256 ? 0 : g->ss == 512 ? 1 : 2, i;
    if (!p_ddpt) {
        unsigned far *v = (unsigned far *)MK_FP(0, 0x78);
        p_ddpt = (uint8_t far *)MK_FP(v[1], v[0]);
    }
    if (!p_saved) {
        for (i = 0; i < 11; ++i) p_save[i] = p_ddpt[i];
        p_saved = 1;
    }
    for (i = 0; i < 11; ++i) p_ddpt[i] = ddpt_param[k][i];
    p_ddpt[4] = (uint8_t)g->spt;
    p_spt = g->spt;
}

static int io(unsigned cmd, int c, int h, int r, int n, void *buf);

static int drive_bl(void)
{
    union REGS r;
    r.h.ah = 8;
    r.h.dl = (uint8_t)p_drv;
    int86(0x13, &r, &r);
    return r.x.cflag ? 0 : r.h.bl;
}

static void media_set(Geo const* g)
{
    uint8_t far* m = (uint8_t far*)MK_FP(0x40, 0x90 + p_drv);
    int bl;
    if (g->cyl > 42) {
        if (p_media_saved >= 0) *m = (uint8_t)p_media_saved;
        p_media_saved = -1;
        return;
    }
    bl = drive_bl();
    if (bl < 2 && !p_dstep) return;
    if (p_media_saved < 0) p_media_saved = *m;
    *m = (uint8_t)(bl == 2 ? 0x74 : 0xB7);
}

int hw_open(char const* drv, Geo const* want)
{
    struct diskinfo_t di;
    static uint8_t sec[1024];
    p_drv = (tolower((uint8_t)drv[0]) - 'a') & 1;
    if (want) ddpt_set(want);
    memset(&di, 0, sizeof(di));
    di.drive = p_drv;
    _bios_disk(_DISK_RESET, &di);
    if (want && want->cyl <= 42) {
        io(_DISK_READ, 0, 0, 1, 1, sec);
        media_set(want);
    }
    return 0;
}

int hw_select(char const* drv)
{
    p_drv = (tolower((uint8_t)drv[0]) - 97) & 1;
    return 0;
}

int hw_default_boot(Geo const* g)
{
    (void)g;
    return 0;
}

int hw_probe_boot(Geo const* g)
{
    (void)g;
    return 0;
}

void hw_close(void)
{
    int i;
    if (p_saved) for (i = 0; i < 11; ++i) p_ddpt[i] = p_save[i];
    p_saved = 0;
    if (p_media_saved >= 0) *(uint8_t far*)MK_FP(0x40, 0x90 + p_drv) = (uint8_t)p_media_saved;
    p_media_saved = -1;
}

static int io(unsigned cmd, int c, int h, int r, int n, void *buf)
{
    struct diskinfo_t di;
    di.drive = p_drv; di.head = h; di.track = c; di.sector = r;
    di.nsectors = n; di.buffer = buf;
    hw_status = (int)((_bios_disk(cmd, &di) >> 8) & 0xff);
    return hw_status;
}

static int size_bad(int c, int h, int r, int ss)
{
    static uint8_t sec[1024];
    int pass, i, n = 0;
    if (ss == 512 || p_size == ss) return 0;
    if (p_size != -ss) {
        for (pass = 0; pass < 2; ++pass) {
            uint8_t fill = (uint8_t)(pass ? 0x5A : 0xA5);
            memset(sec, fill, sizeof(sec));
            if (io(_DISK_READ, c, h, r, 1, sec)) return 0;
            for (i = sizeof(sec); i > n && sec[i - 1] == fill; --i) ;
            if (i > n) n = i;
        }
        p_size = n == ss ? ss : -ss;
        if (p_size < 0 && !p_probing) EPRINTF(stderr, "error: this BIOS does not handle %d byte sectors\n", ss);
    }
    hw_status = 1;
    return p_size < 0;
}

int hw_read(int c, int h, int r, int ss, void *buf)
{
    if (size_bad(c, h, r, ss)) return 1;
    return io(_DISK_READ, c, h, r, 1, buf);
}

int hw_write(int c, int h, int r, int ss, void const* buf)
{
    if (p_size == -ss) { hw_status = 1; return 1; }
    if (io(_DISK_WRITE, c, h, r, 1, (void *)buf)) return hw_status;
    return size_bad(c, h, r, ss);
}

int hw_wprot(void)
{
    static uint8_t sec[1024];
    if (io(_DISK_READ, 0, 0, 1, 1, sec)) return 0;
    return io(_DISK_WRITE, 0, 0, 1, 1, sec) == 3;
}

int hw_read_trk(int c, int h, int first, int nsec, int ss, void *buf)
{
    (void)c; (void)h; (void)first; (void)nsec; (void)ss; (void)buf;
    return -1;
}

int hw_write_trk(int c, int h, int first, int nsec, int ss, void const* buf)
{
    (void)c; (void)h; (void)first; (void)nsec; (void)ss; (void)buf;
    return -1;
}

int hw_format(int c, int h, int nsec, uint8_t const* ids, int ss)
{
    Geo g;
    g.b0 = 0; g.cyl = 80; g.heads = 2; g.spt = nsec; g.ss = ss;
    ddpt_set(&g);
    return io(_DISK_FORMAT, c, h, 1, nsec, (void *)ids);
}

int hw_fmt_prep(void)
{
    return 0;
}

int hw_probe(Geo *g)
{
    static char const* const cand[] = {"", "2hd1024", "1440", "1200", "720", "320", "360", 0};
    uint8_t* buf = dsk_trkbuf(1024);
    int i, rc = -1;
    Geo hint = *g;
    if (!buf) return -1;
    p_probing = 1;
    for (i = 0; rc && cand[i]; ++i) {
        if (i == 0) {
            if (geo_check(&hint)) continue;
            *g = hint;
        } else
            geo_preset(cand[i], g);
        ddpt_set(g);
        media_set(g);
        if (hw_read(0, 0, 1, g->ss, buf) == 0 &&
            hw_read(0, 0, g->spt, g->ss, buf) == 0 &&
            hw_read(g->cyl - 1, 1, g->spt, g->ss, buf) == 0)
            rc = 0;
    }
    p_probing = 0;
    p_size = 0;
    dsk_trkfree(buf);
    return rc;
}

int hw_drive_kind(void)
{
    switch (drive_bl()) {
    case 1: case 2: return 1;
    case 3: case 4: case 5: case 6: return 2;
    }
    return 0;
}
