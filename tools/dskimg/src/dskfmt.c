#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "dsk.h"
#ifdef DSK_OPT_SYS
#include <dos.h>
#endif

static Geo   g_geo;
static int   g_have_geo, g_da = -1, g_b, g_t, g_s, g_boot, g_noboot, g_pseudo, g_sys, g_raw, g_diag, g_il, g_bil = 1, g_skew, g_hskew, g_cskew, g_sk_h, g_sk_c;
static char const* g_fmtname;

static int usage(void)
{
    fputs("usage: dskfmt [opts] drive:    (format a disk)\n"
          "  -f<fmt>            format: 2d 2dd 2hc 2hd 2hd256 2hd512 2hd1024\n"
          "                     2d256 2d512 2dd256 2dd512\n"
          "  -b<bytes>          sector bytes 256|512|1024\n"
          "  -t<n>              tracks (cylinders x 2)\n"
          "  -c<n>              cylinders (= -t<n*2>)\n"
          "  -s<n>              sectors per track\n", stderr);
#ifdef DSK_OPT_IL
    fputs("  -i<n>              interleave (1 = none, default)\n"
          "  --bootil<n>        interleave of the first (boot) track (default 1)\n"
          "  --hskew<n>         skew in sectors from side 0 to side 1 of a\n"
          "                     cylinder (default 0)\n"
          "  --cskew<n>         skew in sectors from side 1 to side 0 of the\n"
          "                     next cylinder (default 0)\n"
          "  --skew<n>          --hskew<n> and --cskew<n> at once\n", stderr);
#endif
    fputs("  --raw              physical format only (no DOS file system)\n", stderr);
#ifdef DSK_OPT_DIAG
    fputs("  --diag             try several track formats on cylinder 0 side 1\n", stderr);
#endif
#ifdef DSK_OPT_SYS
    fputs("  --sys              make an FM-11 MS-DOS system disk: SYS from the\n"
          "                     boot drive, then copy COMMAND.COM (2HD only)\n", stderr);
#endif
#ifdef DSK_OPT_BOOT
    fputs("  -1, --boot128      first track 26 x 128 (FM-11 2HD: F-BASIC, OS-9, FLEX)\n"
          "  -n, --noboot       first track is formatted like the others (default)\n", stderr);
#endif
#ifdef DSK_OPT_DA
    fputs("  --da<hex>          force BIOS device address\n", stderr);
#endif
    return 1;
}

#ifdef DSK_OPT_SYS
static int copy_command(char const* drv)
{
    static char buf[4096];
    union REGS r;
    char src[16], dst[16];
    FILE *fi, *fo;
    size_t n;
    unsigned fd, ft;
    int rc = 0;
    memset(&r, 0, sizeof(r));
    r.x.ax = 0x3305;
    intdos(&r, &r);
    if (!r.h.dl) return -1;
    sprintf(src, "%c:\\COMMAND.COM", 'A' + r.h.dl - 1);
    sprintf(dst, "%c:\\COMMAND.COM", drv[0]);
    fi = fopen(src, "rb");
    if (!fi) { EPRINTF(stderr, "error: cannot open %s\n", src); return -1; }
    fo = fopen(dst, "wb");
    if (!fo) { fclose(fi); EPRINTF(stderr, "error: cannot create %s\n", dst); return -1; }
    while ((n = fread(buf, 1, sizeof(buf), fi)) != 0)
        if (fwrite(buf, 1, n, fo) != n) { rc = -1; break; }
    if (ferror(fi)) rc = -1;
    if (!rc && !_dos_getftime(fileno(fi), &fd, &ft) && !fflush(fo))
        _dos_setftime(fileno(fo), fd, ft);
    fclose(fi);
    if (fclose(fo)) rc = -1;
    if (rc) EPRINTF(stderr, "error: copying %s failed\n", src);
    else printf("COMMAND.COM copied\n");
    return rc;
}

static int make_sys(char const* drv)
{
    char tgt[3];
    char* av[3];
    tgt[0] = drv[0];
    tgt[1] = ':';
    tgt[2] = 0;
    av[0] = "SYS";
    av[1] = tgt;
    av[2] = 0;
    fflush(stdout);
    if (sys_run(2, av)) return -1;
    return copy_command(drv);
}
#endif

static void diag(void)
{
    static struct { int ss, spt, g3, len; } const v[] = {
        {256, 26, 0, 0}, {1024, 8, 0, 0}, {1024, 8, 116, 10416}, {1024, 8, 50, 0}, {1024, 8, 8, 0},
        {1024, 8, 116, 9800}, {512, 15, 0, 0}, {512, 15, 40, 10416}, {1024, 4, 116, 0},
        {1024, 1, 116, 0}, {512, 8, 0, 0}, {256, 8, 0, 0}, {256, 26, 0, 0}
    };
    int i, round, n = (int)(sizeof(v) / sizeof(v[0]));
    char first[8];
    Geo g = g_geo;
    printf("cylinder 0 side 1: each line formats the track with the given sectors\n");
    for (round = 0; round < 2; ++round) {
        if (round) {
            int r0 = trk_format(&g_geo, 0, 0, 0);
            dsk_endline();
            printf("cylinder 0 side 0 (FM, 26 x 128) formatted: %s (status %02x)\n", r0 < 0 ? "FAILED" : "ok", r0 < 0 ? hw_status & 0x1ff : 0);
        }
        printf("%s\n", round ? "after the side 0 format:" : "before the side 0 format:");
        printf("  sectors x bytes  gap3 length  result  (status, first try, early, ticks)\n");
        for (i = 0; i < n; ++i) {
            int r;
            g.ss = v[i].ss;
            g.spt = v[i].spt;
            hw_dbg_g3 = v[i].g3;
            hw_dbg_len = v[i].len;
            r = trk_format(&g, 0, 1, 0);
            dsk_endline();
            if (hw_status0 < 0) strcpy(first, "--");
            else sprintf(first, "%02x", hw_status0 & 0xff);
            printf("  %2d x %-4d       %4d %6d  %-6s  (%02x, %s, %02x, %d)\n", g.spt, g.ss, v[i].g3, v[i].len,
                   r < 0 ? "FAILED" : "ok", r < 0 ? hw_status & 0x1ff : 0, first, hw_early & 0xff, hw_ticks);
        }
    }
    hw_dbg_g3 = 0;
    hw_dbg_len = 0;
}

int main(int argc, char **argv)
{
    char const* v, *drv = 0;
    int i, bn, rc;

    args_slash(argc, argv);
    for (i = 1; i < argc; ++i) {
        char const* p = argv[i];
        if (p[0] == '-' && p[1] == '-') {
            if (strcmp(p, "--raw") == 0) g_raw = 1;
            else if (strcmp(p, "--dstep") == 0) hw_set_dstep(1);
#ifdef DSK_OPT_SYS
            else if (strcmp(p, "--sys") == 0) g_sys = 1;
#endif
#ifdef DSK_OPT_DIAG
            else if (strcmp(p, "--diag") == 0) g_diag = 1;
#endif
            else if ((bn = parse_boot(p, &g_pseudo)) != 0) { if (bn < 0) g_noboot = 1; else g_boot = bn; }
#ifdef DSK_OPT_IL
            else if (strncmp(p, "--bootil", 8) == 0) { if (!arg_value(argc, argv, &i, 8, &v)) return usage(); g_bil = atoi(v); }
            else if (strncmp(p, "--hskew", 7) == 0) { if (!arg_value(argc, argv, &i, 7, &v)) return usage(); g_hskew = atoi(v); g_sk_h = 1; }
            else if (strncmp(p, "--cskew", 7) == 0) { if (!arg_value(argc, argv, &i, 7, &v)) return usage(); g_cskew = atoi(v); g_sk_c = 1; }
            else if (strncmp(p, "--skew", 6) == 0) { if (!arg_value(argc, argv, &i, 6, &v)) return usage(); g_skew = atoi(v); }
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
#ifdef DSK_OPT_IL
            case 'i': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_il = atoi(v); break;
#endif
            case 's': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_s = atoi(v); break;
#ifdef DSK_OPT_BOOT
            case '1': g_boot = 128; break;
            case 'n': g_noboot = 1; break;
#endif
            default: return usage();
            }
        } else if (!drv) drv = p;
        else return usage();
    }
    if (!drv) return usage();
    if (!dsk_drive_ok(drv)) return 1;

    if (g_fmtname) {
        hw_select(drv);
        dsk_drive_kind = hw_drive_kind();
        if (geo_preset(g_fmtname, &g_geo)) { EPRINTF(stderr, "error: unknown -f%s\n", g_fmtname); return 1; }
        g_have_geo = 1;
    } else if (g_b && g_t && g_s) {
        g_geo.heads = 2;
        g_have_geo = 1;
    }
    if (!g_have_geo) { EPRINTF(stderr, "error: give -f or all of -b -t -s\n"); return 1; }
    if (g_b) g_geo.ss = g_b;
    if (g_t) g_geo.cyl = (g_t + 1) / 2;
    if (g_s) g_geo.spt = g_s;
    g_geo.il = g_il;
    g_geo.bil = g_bil;
    g_geo.hskew = g_sk_h ? g_hskew : g_skew;
    g_geo.cskew = g_sk_c ? g_cskew : g_skew;
    if (geo_check(&g_geo)) { EPRINTF(stderr, "error: bad geometry\n"); return 1; }
    if (g_boot) geo_set_boot(&g_geo, g_boot);
    else if (!g_noboot && g_diag) geo_set_boot(&g_geo, hw_default_boot(&g_geo));
    if (g_sys && (g_raw || g_diag || g_pseudo || g_geo.b0 || g_geo.ss != 1024 || g_geo.spt != 8 || g_geo.cyl != 77 || g_geo.heads != 2)) {
        EPRINTF(stderr, "error: --sys needs the format 2hd1024 (77 cylinders)\n");
        return 1;
    }

    if (g_da >= 0) hw_set_da(g_da);
    if (!hw_write_ok(&g_geo)) {
        EPRINTF(stderr, "error: writing 2D (80 track, low density) disks is not supported on this target\n");
        return 1;
    }
    if (hw_open(drv, &g_geo)) { EPRINTF(stderr, "cannot open drive '%s'\n", drv); return 1; }
    geo_print(&g_geo, "options");
    if (dsk_wprot_check(drv)) { hw_close(); return 1; }
    if (g_diag) { diag(); hw_close(); return 0; }
    rc = fmt_all(&g_geo, g_pseudo);
    if (!rc && !g_raw) {
        if (g_geo.b0 == 128 && g_geo.heads == 2) {
            rc = fs_fm11(&g_geo);
        } else if (g_geo.ss >= 512 && !g_geo.b0) {
            rc = fs_plain(&g_geo);
        } else if (g_geo.ss == 256 && !g_geo.b0 && g_geo.heads == 2) {
            rc = fs_fm11(&g_geo);
        } else {
            printf("note: no DOS file system written (this format has none)\n");
        }
    }
    hw_close();
#ifdef DSK_OPT_SYS
    if (!rc && g_sys) rc = make_sys(drv);
#endif
    if (rc) { EPRINTF(stderr, "failed (status %02x)\n", hw_status & 0x1ff); return 1; }
    printf("ok\n");
    return 0;
}
