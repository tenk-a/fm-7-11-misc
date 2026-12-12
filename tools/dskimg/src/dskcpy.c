#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <malloc.h>
#include "dsk.h"

static Geo   g_geo;
static int   g_have_geo, g_da = -1, g_b, g_t, g_s, g_boot, g_noboot, g_pseudo, g_format;
static int   g_retry = 5;
static char const* g_fmtname;

static char const* g_how = "options";

static char const* s_src, *s_dst;
static uint8_t* s_trk;
static char    s_tm[SPT_MAX];
static int     s_errs, s_werrs, s_need_fmt, s_fmt_first;

static int s_rst;

static int read_one(int c, int h)
{
    int ok;
    hw_select(s_src);
    ok = trk_read(&g_geo, c, h, g_retry, s_trk, s_tm, g_pseudo);
    s_rst = hw_status & 0xff;
    return ok;
}

static int write_one(int c, int h, int ok, int rst)
{
    int ss, sp = trk_geo(&g_geo, c, h, &ss);
    char m[64];
    hw_select(s_dst);
    if ((s_need_fmt || (s_fmt_first && c == 0 && h == 0)) && trk_format(&g_geo, c, h, g_pseudo) < 0) return -1;
    s_werrs += trk_write(&g_geo, c, h, s_trk, g_pseudo);
    sprintf(m, "copied %2d sector(s)", ok);
    if (ok < sp) sprintf(m + strlen(m), "  (read error:%2d sector(s), status %02x)", sp - ok, rst);
    printf("%cT%02d: %-34s", 13, c * g_geo.heads + h, m);
    fflush(stdout);
    dsk_inprog = 1;
    if (ok < sp) dsk_endline();
    s_errs += sp - ok;
    return 0;
}

#if defined(__I86__) || defined(DSK_BATCH)
#define Q_MAX 200

static uint8_t far* far* q_trk;
static int          q_n;

static int trk_bytes(int c, int h)
{
    int ss, sp = trk_geo(&g_geo, c, h, &ss);
    return sp * ((g_pseudo && ss == 128) ? 256 : ss);
}

static int write_queue(void)
{
    int i, rc = 0;
    dsk_endline();
    for (i = 0; i < q_n && !rc; ++i) {
        uint8_t far* p = q_trk[i];
        _fmemcpy(s_trk, p + 4, trk_bytes(p[0], p[1]));
        rc = write_one(p[0], p[1], p[2], p[3]);
    }
    dsk_endline();
    q_n = 0;
    return rc;
}

static int copy_disk(void)
{
    int c, h, cap = 0, total = g_geo.cyl * g_geo.heads;
    q_trk = (uint8_t far* far*)_fmalloc(Q_MAX * sizeof(uint8_t far*));
    if (q_trk) cap = dsk_qalloc(q_trk, total < Q_MAX ? total : Q_MAX, 4 + geo_trk_bytes(&g_geo, g_pseudo));
    dsk_qshow(cap, total);
    for (c = 0; c < g_geo.cyl; ++c)
        for (h = 0; h < g_geo.heads; ++h) {
            unsigned len = (unsigned)trk_bytes(c, h);
            uint8_t far* p;
            int ok;
            if (q_n >= cap && q_n && write_queue()) return -1;
            ok = read_one(c, h);
            if (!cap) {
                if (write_one(c, h, ok, s_rst)) return -1;
                continue;
            }
            p = q_trk[q_n++];
            p[0] = (uint8_t)c; p[1] = (uint8_t)h; p[2] = (uint8_t)ok; p[3] = (uint8_t)s_rst;
            _fmemcpy(p + 4, s_trk, len);
            printf("%cT%02d: read into memory (%3d track(s))   ", 13, c * g_geo.heads + h, q_n);
            fflush(stdout);
            dsk_inprog = 1;
        }
    return write_queue();
}
#else
static int copy_disk(void)
{
    int c, h, ok;
    for (c = 0; c < g_geo.cyl; ++c)
        for (h = 0; h < g_geo.heads; ++h) {
            ok = read_one(c, h);
            if (write_one(c, h, ok, s_rst)) return -1;
        }
    return 0;
}
#endif

static int usage(void)
{
    fputs("usage: dskcpy [opts] src_drive: dst_drive:    (disk -> disk)\n"
          "  -f<fmt>            format: 2d 2dd 2hc 2hd 2hdjp 2hd256 2hd512 2hd1024\n"
          "                     2d256 2d512 2dd256 2dd512\n"
          "  -b<bytes>          sector bytes 256|512|1024\n"
          "  -t<n>              tracks (cylinders x 2)\n"
          "  -c<n>              cylinders (= -t<n*2>)\n"
          "  -s<n>              sectors per track\n"
          "  -r<n>              retry count (default 5)\n"
          "  -F, --format       format all destination tracks first even when\n"
          "                     the format is the same\n", stderr);
    usage_tail();
    fputs("The destination is formatted per track when it differs from the\n"
          "source format.\n", stderr);
    return 1;
}

int main(int argc, char **argv)
{
    char const* v, *pos[2];
    int np = 0, i, bn, ss;

#ifdef __I86__
    _amblksiz = 512;
#endif
    args_slash(argc, argv);
    for (i = 1; i < argc; ++i) {
        char const* p = argv[i];
        if (p[0] == '-' && p[1] == '-') {
            if (strcmp(p, "--format") == 0) g_format = 1;
            else if (strcmp(p, "--dstep") == 0) hw_set_dstep(1);
            else if ((bn = parse_boot(p, &g_pseudo)) != 0) { if (bn < 0) g_noboot = 1; else g_boot = bn; }
#ifdef DSK_OPT_SLOW
            else if (strcmp(p, "--slow") == 0) dsk_slow = 1;
#endif
#ifdef DSK_OPT_DA
            else if (strncmp(p, "--da", 4) == 0) { if (!arg_value(argc, argv, &i, 4, &v)) return usage(); g_da = (int)strtol(v, 0, 16); }
#endif
            else return usage();
        } else if (p[0] == '-') {
            switch (p[1]) {
            case 'f': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_fmtname = v; break;
            case 'b': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_b = atoi(v); break;
            case 't': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_t = atoi(v); break;
            case 'c': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_t = atoi(v) * 2; break;
            case 's': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_s = atoi(v); break;
            case 'r': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_retry = atoi(v); break;
#ifdef DSK_OPT_BOOT
            case '1': g_boot = 128; break;
            case 'n': g_noboot = 1; break;
#endif
            case 'F': g_format = 1; break;
            default: return usage();
            }
        } else if (np < 2) pos[np++] = p;
        else return usage();
    }
    if (np != 2) return usage();
    if (g_retry < 1) g_retry = 1;
    if (g_retry > 16) g_retry = 16;
    if (g_da >= 0) hw_set_da(g_da);

    if (hw_open(pos[0], 0)) { EPRINTF(stderr, "cannot open drive '%s'\n", pos[0]); return 1; }
    if (hw_open(pos[1], 0)) { EPRINTF(stderr, "cannot open drive '%s'\n", pos[1]); return 1; }
    hw_select(pos[1]);
    dsk_drive_kind = hw_drive_kind();
    hw_select(pos[0]);
    if (g_fmtname) {
        if (geo_preset(g_fmtname, &g_geo)) { EPRINTF(stderr, "error: unknown -f%s\n", g_fmtname); return 1; }
        g_have_geo = 1;
    } else if (g_b && g_t && g_s) {
        g_geo.heads = 2;
        g_have_geo = 1;
    } else if (g_b || g_t || g_s) {
        if (hw_probe(&g_geo)) { EPRINTF(stderr, "error: cannot detect format; give -f or all of -b -t -s\n"); return 1; }
        g_how = "detected+options";
        g_have_geo = 1;
    }
    if (g_have_geo) {
        if (g_b) g_geo.ss = g_b;
        if (g_t) g_geo.cyl = (g_t + 1) / 2;
        if (g_s) g_geo.spt = g_s;
    } else {
        if (hw_probe(&g_geo)) { EPRINTF(stderr, "error: cannot detect format; give -f\n"); return 1; }
        g_how = "detected";
    }
    if (geo_check(&g_geo)) { EPRINTF(stderr, "error: bad geometry\n"); return 1; }

    hw_open(pos[0], &g_geo);
    if (g_boot) {
        geo_set_boot(&g_geo, g_boot);
    } else if (g_noboot) {
        g_geo.b0 = 0;
    } else if (!dsk_probed_boot) {
        geo_set_boot(&g_geo, hw_default_boot(&g_geo));
    }
    geo_print(&g_geo, g_how);
    if (!hw_write_ok(&g_geo)) {
        EPRINTF(stderr, "error: writing 2D (80 track, low density) disks is not supported on this target\n");
        return 1;
    }
    s_trk = dsk_trkbuf(geo_trk_bytes(&g_geo, g_pseudo));
    if (!s_trk) { EPRINTF(stderr, "error: not enough memory for a track buffer\n"); return 1; }
    hw_open(pos[0], &g_geo);
    hw_open(pos[1], &g_geo);

    hw_select(pos[1]);
    if (!g_format) {
        printf("checking the destination format...");
        fflush(stdout);
        s_need_fmt = !geo_same(&g_geo, s_trk);
        if (!s_need_fmt) {
            int n = trk_geo(&g_geo, 0, 0, &ss);
            if (g_pseudo && ss == 128) ss = 256;
            s_fmt_first = !trk_same(0, 0, 1, n, ss, s_trk);
        }
        printf(" %s\n", s_need_fmt ? "differs: the disk will be formatted"
                      : s_fmt_first ? "first track differs: it will be formatted" : "same");
        fflush(stdout);
        if (dsk_wprot_check(pos[1])) return 1;
        if ((s_need_fmt || s_fmt_first) && hw_fmt_prep()) return 1;
    } else {
        if (dsk_wprot_check(pos[1])) return 1;
        if (fmt_all(&g_geo, g_pseudo)) { EPRINTF(stderr, "failed\n"); return 1; }
    }

    s_src = pos[0]; s_dst = pos[1];
    if (copy_disk()) { EPRINTF(stderr, "failed\n"); return 1; }
    hw_close();
    dsk_endline();
    if (s_errs || s_werrs) {
        printf("%d read error sector(s), %d write error sector(s)\n", s_errs, s_werrs);
        return 1;
    }
    printf("ok\n");
    return 0;
}
