#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include "dsk.h"

int trk_geo(Geo const* g, int c, int h, int *ss)
{
    if (c == 0 && h == 0 && g->b0) {
        *ss = g->b0;
        return geo_bspt(g);
    }
    *ss = g->ss;
    return g->spt;
}

static int rd2(int c, int h, int r, int ss, uint8_t *buf)
{
    return hw_read(c, h, r, ss, buf) == 0 || hw_read(c, h, r, ss, buf) == 0;
}

int trk_same(int c, int h, int r0, int r1, int ss, uint8_t *buf)
{
    return rd2(c, h, r0, ss, buf) && rd2(c, h, r1, ss, buf);
}

int geo_same(Geo const* g, uint8_t *buf)
{
    int h = g->heads - 1;
    int c = (h == 0 && g->b0) ? 1 : 0;
    return trk_same(c, h, 1, g->spt, g->ss, buf) && trk_same(g->cyl - 1, h, 1, g->spt, g->ss, buf);
}

int geo_probe_boot(Geo const* g, uint8_t *buf)
{
    if (trk_same(0, 0, 1, BOOT_SPT, 128, buf)) return 128;
    return trk_same(0, 0, 1, g->spt, g->ss, buf) ? 0 : -1;
}

int geo_probe(Geo *g, uint8_t *buf)
{
    int b;
    g->heads = 2;
    g->b0 = 0;
    if (!geo_same(g, buf)) return -1;
    b = geo_probe_boot(g, buf);
    if (b < 0) return -1;
    g->b0 = b;
    dsk_probed_boot = 1;
    return 0;
}

int trk_read(Geo const* g, int c, int h, int retry, uint8_t *buf, char *mrk, int pseudo)
{
    int ss, s, rt, ok = 0, rs;
    int nsec = trk_geo(g, c, h, &ss);
    rs = (pseudo && ss == 128) ? 256 : ss;
    memset(mrk, 'x', (size_t)nsec);
    if (nsec > 1 && hw_read_trk(c, h, 1, nsec, rs, buf) == 0) {
        memset(mrk, '.', (size_t)nsec);
        ok = nsec;
    } else
        memset(buf, 0, (size_t)nsec * rs);
    for (rt = 0; rt < retry && ok < nsec; ++rt)
        for (s = 0; s < nsec; ++s)
            if (mrk[s] == 'x' && hw_read(c, h, s + 1, rs, buf + s * rs) == 0) {
                mrk[s] = '.';
                ++ok;
            }
    if (rs != ss)
        for (s = 1; s < nsec; ++s)
            memmove(buf + s * ss, buf + s * rs, (size_t)ss);
    return ok;
}

int trk_write(Geo const* g, int c, int h, uint8_t const* buf, int pseudo)
{
    static uint8_t pb[256];
    int ss, s, rt, st, errs = 0;
    int nsec = trk_geo(g, c, h, &ss);
    if (nsec > 1 && !(pseudo && ss == 128) && hw_write_trk(c, h, 1, nsec, ss, buf) == 0) return 0;
    for (s = 0; s < nsec; ++s) {
        uint8_t const* p = buf + s * ss;
        int sz = ss;
        if (pseudo && ss == 128) {
            memcpy(pb, p, 128);
            memset(pb + 128, 0, 128);
            p = pb;
            sz = 256;
        }
        st = 1;
        for (rt = 0; rt < 3 && st; ++rt)
            st = hw_write(c, h, s + 1, sz, p);
        if (st) {
            ++errs;
            EPRINTF(stderr, "write error: cyl %d head %d sect %d status %02x\n", c, h, s + 1, hw_status & 0xff);
        }
    }
    return errs;
}

static void sec_order(Geo const* g, int c, int h, int nsec, int *ord)
{
    int s, pos = 0, il, off;
    if (c == 0 && h == 0 && g->b0) {
        il = g->bil;
        off = 0;
    } else {
        il = g->il;
        off = (int)(((long)c * (g->hskew + g->cskew) + (long)h * g->hskew) % nsec);
    }
    if (il < 1) il = 1;
    int slot[SPT_MAX];
    if (off < 0) off += nsec;
    for (s = 0; s < nsec; ++s) slot[s] = 0;
    for (s = 1; s <= nsec; ++s) {
        while (slot[pos]) pos = (pos + 1) % nsec;
        slot[pos] = s;
        pos = (pos + il) % nsec;
    }
    for (s = 0; s < nsec; ++s) ord[(s + off) % nsec] = slot[s];
}

int trk_format(Geo const* g, int c, int h, int pseudo)
{
    uint8_t ids[SPT_MAX * 4];
    int ord[SPT_MAX];
    int s, ss;
    int nsec = trk_geo(g, c, h, &ss);
    if (pseudo && ss == 128) ss = 256;
    sec_order(g, c, h, nsec, ord);
    for (s = 0; s < nsec; ++s) {
        ids[s * 4] = (uint8_t)c;
        ids[s * 4 + 1] = (uint8_t)h;
        ids[s * 4 + 2] = (uint8_t)ord[s];
        ids[s * 4 + 3] = (uint8_t)ss_to_n(ss);
    }
    if (hw_format(c, h, nsec, ids, ss)) {
        EPRINTF(stderr, "format error: cyl %d head %d sect %d x %d bytes status %02x (first try %02x)\n", c, h, nsec, ss, hw_status & 0x1ff, hw_status0 & 0x1ff);
        return -1;
    }
    return nsec;
}

int fmt_all(Geo const* g, int pseudo)
{
    int c, h, n;
    for (c = 0; c < g->cyl; ++c)
        for (h = 0; h < g->heads; ++h) {
            n = trk_format(g, c, h, pseudo);
            if (n < 0) return -1;
            printf("%cF%02d: formatted %2d sector(s)", 13, c * g->heads + h, n);
            fflush(stdout);
            dsk_inprog = 1;
        }
    dsk_endline();
    return 0;
}
