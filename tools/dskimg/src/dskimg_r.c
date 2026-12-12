#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <direct.h>
#include <malloc.h>
#include "dsk.h"
#ifdef __I86__
#include <dos.h>
#endif

static char const* o_fmt = "img";
static Geo   g_geo;
static int   g_have_geo, g_zip, g_jname, g_repeat, g_retry = 5, g_da = -1;
static int   g_b, g_t, g_s, g_boot, g_noboot, g_pseudo;
static char const* g_fmtname, *g_dir = "", *g_out;

static FILE *o_fp;
static uint32_t o_crc, o_usize, o_csize;
static int  o_isd88, o_err;

static uint8_t* s_trk;
static uint8_t  s_bad[(CYL_MAX * 2 * SPT_MAX + 7) / 8];

static int is_bad(int i)
{
    return (s_bad[i >> 3] >> (i & 7)) & 1;
}

#if defined(__I86__) || defined(DSK_BATCH)
#define OB_MAX   256

static uint8_t far* far* ob_c;
static unsigned far* ob_len;
static unsigned far* ob_cap;
static int ob_n;

static int ob_new(void)
{
    unsigned sz;
    uint8_t far* c;
    if (ob_n >= OB_MAX) return 0;
    for (sz = 16384U; sz >= 1024U; sz >>= 2) {
        c = (uint8_t far*)_fmalloc(sz);
        if (c) {
            ob_c[ob_n] = c; ob_len[ob_n] = 0; ob_cap[ob_n] = sz; ++ob_n;
            return 1;
        }
    }
    return 0;
}

static int ob_write(uint8_t far* p, unsigned n)
{
#ifdef __I86__
    unsigned w;
    return _dos_write(fileno(o_fp), p, n, &w) == 0 && w == n;
#else
    static uint8_t bb[512];
    unsigned o, k;
    for (o = 0; o < n; o += k) {
        k = n - o > sizeof(bb) ? (unsigned)sizeof(bb) : n - o;
        _fmemcpy(bb, p + o, k);
        if (fwrite(bb, 1, k, o_fp) != k) return 0;
    }
    return 1;
#endif
}

static void ob_flush(void)
{
    int i, ok = 1;
    uint32_t sum = 0;
    if (!ob_n) return;
    for (i = 0; i < ob_n; ++i) sum += ob_len[i];
    if (o_err) {
        for (i = 0; i < ob_n; ++i) _ffree(ob_c[i]);
        ob_n = 0;
        return;
    }
    dsk_endline();
    printf("writing %luKB to the image file...", (unsigned long)((sum + 1023) >> 10));
    fflush(stdout);
    fflush(o_fp);
    for (i = 0; i < ob_n; ++i) {
        if (ok && !ob_write(ob_c[i], ob_len[i])) ok = 0;
        _ffree(ob_c[i]);
    }
    ob_n = 0;
    if (!ok) o_err = 1;
    printf(ok ? " done\n" : " error\n");
}

static void ob_put(uint8_t const* p, unsigned n)
{
    if (!ob_c) {
        ob_c = (uint8_t far* far*)_fmalloc(OB_MAX * sizeof(uint8_t far*));
        ob_len = ob_c ? (unsigned far*)_fmalloc(OB_MAX * sizeof(unsigned)) : 0;
        ob_cap = ob_len ? (unsigned far*)_fmalloc(OB_MAX * sizeof(unsigned)) : 0;
    }
    while (n) {
        unsigned k;
        if (!ob_cap) { fwrite(p, 1, n, o_fp); return; }
        if (!ob_n || ob_len[ob_n - 1] == ob_cap[ob_n - 1]) {
            if (!ob_new()) {
                ob_flush();
                if (!ob_new()) { fwrite(p, 1, n, o_fp); return; }
            }
        }
        k = ob_cap[ob_n - 1] - ob_len[ob_n - 1];
        if (k > n) k = n;
        _fmemcpy(ob_c[ob_n - 1] + ob_len[ob_n - 1], p, k);
        ob_len[ob_n - 1] += k;
        p += k; n -= k;
    }
}
#else
static void ob_flush(void) {}
static void ob_put(uint8_t const* p, unsigned n) { fwrite(p, 1, n, o_fp); }
#endif

static void sink_file(void *ud, uint8_t const* p, unsigned n)
{
    (void)ud;
    ob_put(p, n);
    o_csize += n;
}

static void out_data(uint8_t const* p, unsigned n)
{
    o_usize += n;
    if (g_zip) { o_crc = crc32_update(o_crc, p, n); defl_push(p, n); }
    else { ob_put(p, n); o_csize += n; }
}

static char const* g_how = "options";

static int usage(void)
{
    fputs("usage: dskimg_r [opts] src_drive: [dst_img_file]    (disk -> image)\n"
          "  -f<fmt>            format: 2d 2dd 2hc 2hd 2hdjp 2hd256 2hd512 2hd1024\n"
          "                     2d256 2d512 2dd256 2dd512\n"
          "  -b<bytes>          sector bytes 256|512|1024\n"
          "  -t<n>              tracks (cylinders x 2) 2..170\n"
          "  -c<n>              cylinders (= -t<n*2>)\n"
          "  -s<n>              sectors per track 1..26\n"
          "  -d<dir>            output directory\n"
          "  -z                 zip (deflate fast)\n"
          "  -j                 auto file name YYMDDhmm\n"
          "  -r<n>              retry count (default 5)\n"
          "  -e, --ext<ext>     output extension / format: img | d88 | d77 | d11\n"
          "  --repeat           loop for next disk\n", stderr);
    usage_tail();
    return 1;
}

static int is_abs(char const* p)
{
    return p[0] == '/' || p[0] == '\\' || (p[0] && p[1] == ':');
}

static void make_dirs(char const* file)
{
    char tmp[300];
    char *p;
    strcpy(tmp, file);
    p = tmp;
    if (p[0] && p[1] == ':') p += 2;
    while (*p == '/' || *p == '\\') ++p;
    for (; *p; ++p) {
        if (*p == '/' || *p == '\\') {
            char c = *p;
            *p = 0;
            mkdir(tmp);
            *p = c;
        }
    }
}

static void set_ext(char *path, char const* ext)
{
    char *e = (char *)path_ext(path);
    if (*e) strcpy(e, ext);
    else { strcat(path, "."); strcat(path, ext); }
}

static int write_imh(char const* name, Geo const* g)
{
    char path[300];
    FILE *fp;
    int c, h, s, n = 0;
    int ncol = (g->b0 && geo_bspt(g) > g->spt) ? geo_bspt(g) : g->spt;
    strcpy(path, name);
    set_ext(path, "imh");
    fp = fopen(path, "wt");
    if (!fp) { EPRINTF(stderr, "cannot open '%s'\n", path); return -1; }
    fprintf(fp, "   ");
    for (s = 0; s < ncol; ++s) fprintf(fp, "%x", s & 15);
    fprintf(fp, "\n");
    for (c = 0; c < g->cyl; ++c)
        for (h = 0; h < g->heads; ++h) {
            fprintf(fp, "%2d ", n++);
            for (s = 0; s < ncol; ++s)
                fputc(is_bad((c * g->heads + h) * SPT_MAX + s) ? 'x' : '.', fp);
            fputc('\n', fp);
        }
    n = ferror(fp);
    if (fclose(fp) || n) { EPRINTF(stderr, "error: cannot write '%s' (disk full?)\n", path); return -1; }
    return 0;
}

static int read_disk(char const* outname, Geo const* g)
{
    char tm[SPT_MAX];
    uint8_t* trk = s_trk;
    char path[300], inner[100];
    uint8_t hdr[D88_HDR];
    int c, h, s, errs = 0;

    strcpy(path, outname);
    if (g_zip) {
        char *b, *b2;
        set_ext(path, "zip");
        strcpy(inner, outname);
        b = strrchr(inner, '/'); b2 = strrchr(inner, '\\');
        if (b2 > b) b = b2;
        if (b) memmove(inner, b + 1, strlen(b));
        set_ext(inner, o_fmt);
    } else if (!*path_ext(path))
        set_ext(path, o_fmt);

    if (g_zip && defl_begin(sink_file, 0)) { EPRINTF(stderr, "error: not enough memory for -z (20 KB)\n"); return -1; }
    make_dirs(path);
    o_fp = fopen(path, "wb");
    if (!o_fp) { EPRINTF(stderr, "cannot open '%s'\n", path); return -1; }
    o_crc = 0; o_usize = 0; o_csize = 0; o_err = 0;
    if (g_zip) zip_write_local(o_fp, inner);
    if (o_isd88) { d88_header(hdr, g); out_data(hdr, D88_HDR); }

    memset(s_bad, 0xFF, sizeof(s_bad));
    for (c = 0; c < g->cyl && !o_err; ++c) {
        for (h = 0; h < g->heads && !o_err; ++h) {
            int ss, tn = c * g->heads + h;
            int sp = trk_geo(g, c, h, &ss);
            int ok = trk_read(g, c, h, g_retry, trk, tm, g_pseudo);
            for (s = 0; s < sp; ++s)
                if (tm[s] == '.') s_bad[(tn * SPT_MAX + s) >> 3] &= (uint8_t)~(1 << ((tn * SPT_MAX + s) & 7));
            printf("%cT%02d: read %2d sector(s).", 13, tn, ok);
            if (ok < sp) printf("  (error:%2d sector(s), status %02x)", sp - ok, hw_status & 0xff);
            fflush(stdout);
            dsk_inprog = 1;
            if (ok < sp) dsk_endline();
            errs += sp - ok;
            if (o_isd88) {
                for (s = 0; s < sp; ++s) {
                    uint8_t sh[16];
                    memset(sh, 0, 16);
                    sh[0] = (uint8_t)c; sh[1] = (uint8_t)h; sh[2] = (uint8_t)(s + 1);
                    sh[3] = (uint8_t)ss_to_n(ss);
                    sh[4] = (uint8_t)sp;
                    sh[14] = (uint8_t)ss; sh[15] = (uint8_t)(ss >> 8);
                    sh[6] = (uint8_t)(ss == 128 ? 0x40 : 0);
                    sh[8] = is_bad(tn * SPT_MAX + s) ? 0xB0 : 0;
                    out_data(sh, 16);
                    out_data(trk + s * ss, ss);
                }
            } else
                out_data(trk, sp * ss);
            if (ferror(o_fp)) o_err = 1;
        }
    }
    if (g_zip && !o_err) defl_end();
    ob_flush();
    if (g_zip && !o_err) zip_finish(o_fp, inner, o_crc, o_csize, o_usize);
    if (ferror(o_fp)) o_err = 1;
    if (fclose(o_fp)) o_err = 1;
    dsk_endline();
    if (o_err) {
        remove(path);
        EPRINTF(stderr, "error: cannot write '%s' (disk full?)\n", path);
        return -1;
    }
    if (errs) printf("%d error sector(s)\n", errs); else printf("ok\n");
    if (errs && !o_isd88) return write_imh(path, g);
    return 0;
}

static int build_name(char *out, int first)
{
    char tmp[200];
    size_t n;
    if (first && g_out) strcpy(tmp, g_out);
    else if (g_jname) auto_name(tmp, o_fmt);
    else {
        dsk_endline();
        printf("output name%s: ", first ? "" : " (empty to quit)");
        fflush(stdout);
        if (!fgets(tmp, sizeof(tmp), stdin)) return -1;
        tmp[strcspn(tmp, "\r\n")] = 0;
        if (!tmp[0]) return -1;
    }
    if (is_abs(tmp) || !*g_dir) strcpy(out, tmp);
    else {
        strcpy(out, g_dir);
        n = strlen(out);
        if (out[n - 1] != '/' && out[n - 1] != '\\' && out[n - 1] != ':')
            strcat(out, "/");
        strcat(out, tmp);
    }
    return 0;
}

int main(int argc, char **argv)
{
    char const* drv = 0, *v;
    char name[300];
    int i, first = 1, bn, rc = 0;

#ifdef __I86__
    _amblksiz = 512;
#endif
    args_slash(argc, argv);
    for (i = 1; i < argc; ++i) {
        char const* p = argv[i];
        if (p[0] == '-' && p[1] == '-') {
            if (strncmp(p, "--ext", 5) == 0) { if (!arg_value(argc, argv, &i, 5, &v)) return usage(); o_fmt = v; }
            else if (strcmp(p, "--repeat") == 0) g_repeat = 1;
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
            case 'd': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_dir = v; break;
            case 'z': g_zip = 1; break;
            case 'j': g_jname = 1; break;
#ifdef DSK_OPT_BOOT
            case '1': g_boot = 128; break;
            case 'n': g_noboot = 1; break;
#endif
            case 'e': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); o_fmt = v; break;
            default: return usage();
            }
        } else if (!drv) drv = p;
        else if (!g_out) g_out = p;
        else return usage();
    }
    if (!drv) return usage();
    if (g_retry < 1) g_retry = 1;
    if (g_retry > 16) g_retry = 16;
    if (g_out && !strcmp(o_fmt, "img") && (ext_is(g_out, "d88") || ext_is(g_out, "d77") || ext_is(g_out, "d11")))
        o_fmt = path_ext(g_out);
    if (strcmp(o_fmt, "img") && strcmp(o_fmt, "d88") && strcmp(o_fmt, "d77") && strcmp(o_fmt, "d11")) {
        EPRINTF(stderr, "error: --ext must be img, d88, d77 or d11\n");
        return 1;
    }
    o_isd88 = strcmp(o_fmt, "img") != 0;
    if (g_zip && defl_alloc()) { EPRINTF(stderr, "error: not enough memory for -z (20 KB)\n"); return 1; }

    if (g_da >= 0) hw_set_da(g_da);
    if (hw_open(drv, 0)) { EPRINTF(stderr, "cannot open drive '%s'\n", drv); return 1; }
    dsk_drive_kind = hw_drive_kind();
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
    if (g_boot) {
        geo_set_boot(&g_geo, g_boot);
    } else if (g_noboot) {
        g_geo.b0 = 0;
    } else if (!dsk_probed_boot) {
        geo_set_boot(&g_geo, hw_default_boot(&g_geo));
    }
    geo_print(&g_geo, g_how);
    s_trk = dsk_trkbuf(geo_trk_bytes(&g_geo, g_pseudo));
    if (!s_trk) { EPRINTF(stderr, "error: not enough memory for a track buffer\n"); return 1; }
    hw_close();
    hw_open(drv, &g_geo);

    for (;;) {
        if (build_name(name, first)) break;
        if (read_disk(name, &g_geo)) { rc = 1; break; }
        first = 0;
        if (!g_repeat) break;
        if (g_jname) {
            dsk_endline();
            printf("Change disk, then press return (q to quit): ");
            fflush(stdout);
            if (!fgets(name, sizeof(name), stdin) || name[0] == 'q') break;
        }
    }
    hw_close();
    return rc;
}
