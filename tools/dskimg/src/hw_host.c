#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "dsk.h"

int hw_status;

int hw_write_ok(Geo const* g)
{
    (void)g;
    return 1;
}
void hw_set_dstep(int on) { (void)on; }

typedef struct Slot {
    char name[260];
    FILE *fp;
    Geo   g;
} Slot;

static Slot  h_slot[2];
static Slot *h_cur = &h_slot[0];
static int   h_bc = -1, h_bh = -1, h_br = -1;

void hw_set_da(int da) { (void)da; }

int hw_open(char const* drv, Geo const* want)
{
    char const* bad = getenv("DSKIMG_HOSTBAD");
    int i;
    Slot *s = 0;
    if (bad) sscanf(bad, "%d,%d,%d", &h_bc, &h_bh, &h_br);
    for (i = 0; i < 2; ++i)
        if (h_slot[i].fp && !strcmp(h_slot[i].name, drv)) s = &h_slot[i];
    if (!s) {
        for (i = 0; i < 2 && h_slot[i].fp; ++i) ;
        if (i == 2) return -1;
        s = &h_slot[i];
        strncpy(s->name, drv, sizeof(s->name) - 1);
        s->fp = fopen(drv, "rb+");
        if (!s->fp) s->fp = fopen(drv, "wb+");
        if (!s->fp) return -1;
    }
    if (want) s->g = *want;
    h_cur = s;
    return 0;
}

int hw_select(char const* drv)
{
    int i;
    for (i = 0; i < 2; ++i)
        if (h_slot[i].fp && !strcmp(h_slot[i].name, drv)) { h_cur = &h_slot[i]; return 0; }
    return -1;
}

void hw_close(void)
{
    int i;
    for (i = 0; i < 2; ++i) {
        if (h_slot[i].fp) fclose(h_slot[i].fp);
        h_slot[i].fp = 0;
    }
}

int hw_probe(Geo *g)
{
    long sz;
    fseek(h_cur->fp, 0L, SEEK_END);
    sz = ftell(h_cur->fp);
    if (geo_by_size((uint32_t)sz, g)) return -1;
    dsk_probed_boot = 1;
    h_cur->g = *g;
    return 0;
}

static long off(int c, int h, int r, int ss)
{
    Geo const* g = &h_cur->g;
    long t = (long)(c * g->heads + h);
    if (!g->b0) return (t * g->spt + (r - 1)) * ss;
    if (!t) return (long)(r - 1) * g->b0;
    return (long)geo_bspt(g) * g->b0 + ((t - 1) * g->spt + (r - 1)) * (long)ss;
}

int hw_read(int c, int h, int r, int ss, void *buf)
{
    if (c == h_bc && h == h_bh && r == h_br) return 1;
    fseek(h_cur->fp, off(c, h, r, ss), SEEK_SET);
    return fread(buf, 1, ss, h_cur->fp) == (size_t)ss ? 0 : 1;
}

int hw_write(int c, int h, int r, int ss, void const* buf)
{
    fseek(h_cur->fp, off(c, h, r, ss), SEEK_SET);
    return fwrite(buf, 1, ss, h_cur->fp) == (size_t)ss ? 0 : 1;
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
    (void)c; (void)h; (void)nsec; (void)ids; (void)ss;
    return 0;
}

int hw_fmt_prep(void)
{
    return 0;
}

int hw_wprot(void)
{
    char const* wp = getenv("DSKIMG_HOSTWP");
    return wp && !strcmp(wp, h_cur->name);
}

int hw_default_boot(Geo const* g)
{
    (void)g;
    return 0;
}

int hw_drive_kind(void)
{
    return 0;
}
