#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <malloc.h>
#ifdef __I86__
#include <dos.h>
#endif
#include "dsk.h"

static Geo   g_geo, g_img;
static int   g_have_geo, g_da = -1, g_b, g_t, g_s, g_boot, g_pseudo, g_format, g_verify;
static char const* g_fmtname, *g_dir = "", *g_in, *g_imgfmt, *g_drv;

static int   f_auto, f_d88, f_err, f_started, f_need, f_have, f_state;
static uint8_t f_buf[1024];
static int   f_ntrk;
static unsigned f_blk;
static int   f_c, f_h, f_r, f_n, f_size;
static int   f_rawidx;

static uint8_t* tk_data;
static uint8_t* tk_tmp;
static uint8_t* vf_buf;
static unsigned tk_cap;
static uint8_t tk_ids[SPT_MAX * 4];
static int  tk_sz[SPT_MAX];
static int  tk_cnt, tk_c, tk_h, tk_len;
static int  g_errs, g_need_fmt, g_fmt_first;

static int usage(void)
{
    fputs("usage: dskimg_w [opts] src_img_file dst_drive:    (image -> disk)\n"
          "  -f<fmt>            format: 2d 2dd 2hc 2hd 2hd256 2hd512 2hd1024\n"
          "                     2d256 2d512 2dd256 2dd512\n"
          "  -b<bytes>          sector bytes 256|512|1024\n"
          "  -t<n>              tracks (cylinders x 2)\n"
          "  -c<n>              cylinders (= -t<n*2>)\n"
          "  -s<n>              sectors per track\n"
          "  -d<dir>            input directory\n"
          "  -e, --ext<ext>     default extension of the source image when it\n"
          "                     has none: img | d88 | d77 | d11\n"
          "  -v, --verify       read each track back after writing and compare\n"
          "  -F, --format       format all tracks first even when the disk format\n"
          "                     is the same (no image: format only)\n", stderr);
    usage_tail();
    fputs("image: img d88 d77 d11 or zip of one. The disk is formatted when\n"
          "its format (-f/-b/-t/-s, or for d88/d77/d11 the one in the image)\n"
          "differs from the disk.\n", stderr);
    return 1;
}

static int sort_track(void)
{
    int i, j, k, ss = tk_sz[0], n = tk_cnt;
    for (i = 0; i < n; ++i)
        if (tk_sz[i] != ss || tk_ids[i * 4 + 2] < 1 || tk_ids[i * 4 + 2] > n) return 0;
    for (i = 0; i < n; ++i) {
        for (j = i; j < n; ++j)
            if (tk_ids[j * 4 + 2] == i + 1) break;
        if (j == n) return 0;
        if (j != i) {
            memcpy(tk_tmp, tk_data + i * ss, (size_t)ss);
            memcpy(tk_data + i * ss, tk_data + j * ss, (size_t)ss);
            memcpy(tk_data + j * ss, tk_tmp, (size_t)ss);
            k = tk_ids[i * 4 + 2];
            tk_ids[i * 4 + 2] = tk_ids[j * 4 + 2];
            tk_ids[j * 4 + 2] = (uint8_t)k;
        }
    }
    return 1;
}

static int is_image_ext(char const* e)
{
    return !stricmp(e, "img") || !stricmp(e, "d88") || !stricmp(e, "d77") || !stricmp(e, "d11");
}

static void start_disk(void)
{
    Geo tg;
    f_started = 1;
    tg = g_have_geo ? g_geo : g_img;
    if (f_auto) {
        if (!tg.ss) { tg.ss = 256; tg.spt = BOOT_SPT; }
        tg.heads = 2;
        if (geo_check(&tg)) { EPRINTF(stderr, "error: cannot tell the format from the image; give -f\n"); f_err = 1; return; }
    }
    if (!hw_write_ok(&tg)) {
        EPRINTF(stderr, "error: writing 2D (80 track, low density) disks is not supported on this target\n");
        f_err = 1;
        return;
    }
    if (f_d88) tg.b0 = (tk_c == 0 && tk_h == 0 && tk_sz[0] == 128) ? 128 : 0;
    if (hw_open(g_drv, &tg)) { f_err = 1; return; }
    dsk_endline();
    geo_print(&tg, f_auto ? "image" : g_have_geo ? "options" : "image size");
    printf("checking the disk format...");
    fflush(stdout);
    g_need_fmt = !geo_same(&tg, tk_tmp);
    if (!g_need_fmt)
        g_fmt_first = !trk_same(tk_c, tk_h, tk_ids[2], tk_ids[(tk_cnt - 1) * 4 + 2], tk_sz[0], tk_tmp);
    printf(" %s\n", g_need_fmt ? "differs: the disk will be formatted"
                  : g_fmt_first ? "first track differs: it will be formatted" : "same");
    fflush(stdout);
    if (dsk_wprot_check(g_drv)) { f_err = 1; return; }
    if ((g_format || g_need_fmt || g_fmt_first) && hw_fmt_prep()) { f_err = 1; return; }
    if (g_format) {
        if (fmt_all(&tg, g_pseudo)) { f_err = 1; return; }
        g_need_fmt = 0;
        g_fmt_first = 0;
    }
}

static int verify_sector(int i, int off)
{
    int rt, r = tk_ids[i * 4 + 2];
    for (rt = 0; rt < 3; ++rt) {
        if (rt && hw_write(tk_c, tk_h, r, tk_sz[i], tk_data + off)) continue;
        if (hw_read(tk_c, tk_h, r, tk_sz[i], tk_tmp) == 0 && memcmp(tk_tmp, tk_data + off, (size_t)tk_sz[i]) == 0) return 0;
    }
    return 1;
}

static int verify_track(void)
{
    int i, off = 0, bad = 0;
    if (vf_buf && tk_cnt > 1 && sort_track() && hw_read_trk(tk_c, tk_h, 1, tk_cnt, tk_sz[0], vf_buf) == 0
        && memcmp(vf_buf, tk_data, (size_t)tk_len) == 0) return 0;
    for (i = 0; i < tk_cnt; ++i) {
        if (verify_sector(i, off)) {
            ++bad;
            EPRINTF(stderr, "verify error: cyl %d head %d sect %d\n", tk_c, tk_h, tk_ids[i * 4 + 2]);
        }
        off += tk_sz[i];
    }
    g_errs += bad;
    return bad;
}

static void write_track(void)
{
    int i, off = 0, vbad = 0;
    char pmsg[40];
    if (!tk_cnt) return;
    if (!f_started) {
        start_disk();
        if (f_err) return;
    }
    if (g_need_fmt || g_fmt_first) {
        g_fmt_first = 0;
        printf("%cT%02d: %-34s", 13, tk_c * 2 + tk_h, "formatting");
        fflush(stdout);
        if (hw_format(tk_c, tk_h, tk_cnt, tk_ids, tk_sz[0])) {
            EPRINTF(stderr, "format error: cyl %d head %d sect %d x %d bytes status %02x (first try %02x)\n", tk_c, tk_h, tk_cnt, tk_sz[0], hw_status & 0x1ff, hw_status0 & 0x1ff);
            f_err = 1;
            return;
        }
    }
    printf("%cT%02d: %-34s", 13, tk_c * 2 + tk_h, "writing");
    fflush(stdout);
    if (!(tk_cnt > 1 && sort_track() && hw_write_trk(tk_c, tk_h, 1, tk_cnt, tk_sz[0], tk_data) == 0)) {
        for (i = 0; i < tk_cnt; ++i) {
            int rt, st = 1;
            for (rt = 0; rt < 3 && st; ++rt)
                st = hw_write(tk_c, tk_h, tk_ids[i * 4 + 2], tk_sz[i], tk_data + off);
            if (st) {
                ++g_errs;
                EPRINTF(stderr, "write error: cyl %d head %d sect %d status %02x\n", tk_c, tk_h, tk_ids[i * 4 + 2], hw_status & 0xff);
            }
            off += tk_sz[i];
        }
    }
    if (g_verify) {
        printf("%cT%02d: %-34s", 13, tk_c * 2 + tk_h, "verifying");
        fflush(stdout);
        vbad = verify_track();
    }
    sprintf(pmsg, vbad ? "wrote %2d sector(s), verify error" : g_verify ? "wrote and verified %2d sector(s)" : "wrote %2d sector(s)", tk_cnt);
    printf("%cT%02d: %-34s", 13, tk_c * 2 + tk_h, pmsg);
    fflush(stdout);
    dsk_inprog = 1;
    tk_cnt = 0; tk_len = 0;
}

#define Q_MAX 200
#define Q_HDR (8 + SPT_MAX * 4 + SPT_MAX * 2)

static uint8_t far* far* q_trk;
static uint8_t far* q_res;
static int          q_n, q_cap = -1;
static unsigned     q_blk;

static int q_total(void)
{
    return f_d88 ? f_ntrk : g_img.cyl * g_img.heads;
}

static void q_setup(void)
{
    int want = q_total();
    q_cap = 0;
    q_blk = (f_d88 && f_blk) ? f_blk : tk_cap;
    if (want > Q_MAX) want = Q_MAX;
    q_trk = (uint8_t far* far*)_fmalloc(Q_MAX * sizeof(uint8_t far*));
    q_res = q_trk ? (uint8_t far*)_fmalloc(Q_HDR + tk_cap) : 0;
    if (q_res) q_cap = dsk_qalloc(q_trk, want, Q_HDR + q_blk);
    dsk_qshow(q_cap, q_total());
}

static void put_rec(uint8_t far* p)
{
    int k;
    p[0] = (uint8_t)tk_c; p[1] = (uint8_t)tk_h; p[2] = (uint8_t)tk_cnt;
    p[4] = (uint8_t)tk_len; p[5] = (uint8_t)(tk_len >> 8);
    _fmemcpy(p + 8, tk_ids, tk_cnt * 4);
    for (k = 0; k < tk_cnt; ++k) {
        p[8 + SPT_MAX * 4 + k * 2] = (uint8_t)tk_sz[k];
        p[9 + SPT_MAX * 4 + k * 2] = (uint8_t)(tk_sz[k] >> 8);
    }
    _fmemcpy(p + Q_HDR, tk_data, tk_len);
}

static void get_rec(uint8_t far* p)
{
    int k;
    tk_c = p[0]; tk_h = p[1]; tk_cnt = p[2];
    tk_len = p[4] | (p[5] << 8);
    _fmemcpy(tk_ids, p + 8, tk_cnt * 4);
    for (k = 0; k < tk_cnt; ++k) tk_sz[k] = p[8 + SPT_MAX * 4 + k * 2] | (p[9 + SPT_MAX * 4 + k * 2] << 8);
    _fmemcpy(tk_data, p + Q_HDR, tk_len);
}

static void write_queue(void)
{
    int i;
    dsk_endline();
    for (i = 0; i < q_n && !f_err; ++i) {
        get_rec(q_trk[i]);
        write_track();
    }
    dsk_endline();
    q_n = 0;
}

static void flush_track(void)
{
    if (!tk_cnt) return;
    if (!f_started) {
        start_disk();
        if (f_err) return;
    }
    if (q_cap < 0) q_setup();
    if (!q_cap) { write_track(); return; }
    if (q_n >= q_cap || (unsigned)tk_len > q_blk) {
        put_rec(q_res);
        write_queue();
        if (f_err) return;
        get_rec(q_res);
        if ((unsigned)tk_len > q_blk) { write_track(); return; }
    }
    put_rec(q_trk[q_n++]);
    printf("%cT%02d: read into memory (%3d track(s))   ", 13, tk_c * 2 + tk_h, q_n);
    fflush(stdout);
    dsk_inprog = 1;
    tk_cnt = 0; tk_len = 0;
}

static void on_sector(int c, int h, int r, int n, int size, uint8_t const* p)
{
    static uint8_t pbuf[256];
    if (g_pseudo && size == 128) {
        memcpy(pbuf, p, 128);
        memset(pbuf + 128, 0, 128);
        p = pbuf; size = 256; n = 1;
    }
    if (tk_cnt && (c != tk_c || h != tk_h)) flush_track();
    if (f_err) return;
    if (tk_cnt >= SPT_MAX || (unsigned)(tk_len + size) > tk_cap) { EPRINTF(stderr, "error: track too large\n"); f_err = 1; return; }
    if (!tk_cnt) { tk_c = c; tk_h = h; }
    tk_ids[tk_cnt * 4] = (uint8_t)c; tk_ids[tk_cnt * 4 + 1] = (uint8_t)h;
    tk_ids[tk_cnt * 4 + 2] = (uint8_t)r; tk_ids[tk_cnt * 4 + 3] = (uint8_t)n;
    tk_sz[tk_cnt] = size;
    memcpy(tk_data + tk_len, p, size);
    tk_len += size;
    ++tk_cnt;
}

static uint32_t rd32(uint8_t const* p)
{
    return p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static unsigned d88_blk(uint8_t const* s)
{
    uint32_t end = rd32(s + 0x1C), best = 0;
    int i, j;
    for (i = 0; i < 164; ++i) {
        uint32_t o = rd32(s + 0x20 + i * 4), n = end;
        if (!o) continue;
        for (j = 0; j < 164; ++j) {
            uint32_t q = rd32(s + 0x20 + j * 4);
            if (q > o && q < n) n = q;
        }
        if (n <= o + 16) return tk_cap;
        if (n - o - 16 > best) best = n - o - 16;
    }
    return best && best < tk_cap ? (unsigned)best : tk_cap;
}

static int raw_ss(int idx)
{
    return (g_img.b0 && idx < geo_bspt(&g_img)) ? g_img.b0 : g_img.ss;
}

static void step(uint8_t const* s)
{
    if (!f_d88) {
        int per = g_img.heads * g_img.spt;
        int c, h, r, sz, bs = g_img.b0 ? geo_bspt(&g_img) : 0;
        if (g_img.b0 && f_rawidx < bs) { c = 0; h = 0; r = f_rawidx + 1; }
        else {
            int j = g_img.b0 ? f_rawidx - bs + g_img.spt : f_rawidx;
            c = j / per; h = (j / g_img.spt) % g_img.heads; r = j % g_img.spt + 1;
        }
        if (c >= g_img.cyl) { EPRINTF(stderr, "error: image larger than geometry\n"); f_err = 1; return; }
        sz = raw_ss(f_rawidx);
        on_sector(c, h, r, ss_to_n(sz), sz, s);
        ++f_rawidx;
        f_need = raw_ss(f_rawidx);
    } else if (f_state == 0) {
        int i;
        f_ntrk = 0;
        for (i = 0; i < 164; ++i)
            if (s[0x20 + i * 4] | s[0x21 + i * 4] | s[0x22 + i * 4] | s[0x23 + i * 4]) ++f_ntrk;
        g_img.cyl = (f_ntrk + 1) / 2; g_img.heads = 2;
        f_blk = d88_blk(s);
        f_state = 1; f_need = 16;
    } else if (f_state == 1) {
        f_c = s[0]; f_h = s[1]; f_r = s[2]; f_n = s[3];
        f_size = s[14] | (s[15] << 8);
        if (g_img.ss == 0) { g_img.spt = s[4] | (s[5] << 8); g_img.ss = f_size; if (f_size == 128) { g_img.b0 = 128; g_img.ss = 0; } }
        if (f_size <= 0 || f_size > 1024) {
            if (f_size) { EPRINTF(stderr, "error: bad d88 sector size %d\n", f_size); f_err = 1; return; }
            f_need = 16;
        } else { f_state = 2; f_need = f_size; }
    } else {
        on_sector(f_c, f_h, f_r, f_n, f_size, s);
        f_state = 1; f_need = 16;
    }
}

static void feed(void *ud, uint8_t const* p, unsigned n)
{
    (void)ud;
    while (n && !f_err) {
        unsigned take = (unsigned)(f_need - f_have);
        if (!f_have && n >= take) {
            step(p);
            p += take; n -= take;
            continue;
        }
        if (take > n) take = n;
        memcpy(f_buf + f_have, p, take);
        f_have += (int)take; p += take; n -= take;
        if (f_have == f_need) { f_have = 0; step(f_buf); }
    }
}

static int is_abs(char const* p)
{
    return p[0] == '/' || p[0] == '\\' || (p[0] && p[1] == ':');
}

static void read_raw(FILE *fp, uint32_t left)
{
    static uint8_t buf[512];
#ifdef __I86__
    unsigned sz, got, o, k;
    uint8_t far* rb = 0;
    uint8_t far* keep = (uint8_t far*)_fmalloc(4096);
    if (keep) {
        for (sz = 16384U; sz >= 2048U && !rb; sz >>= 1) rb = dsk_farbuf(sz);
        _ffree(keep);
    }
    if (rb) {
        sz <<= 1;
        fseek(fp, ftell(fp), SEEK_SET);
        while (left && !f_err) {
            unsigned n = left > sz ? sz : (unsigned)left;
            if (_dos_read(fileno(fp), rb, n, &got) || !got) break;
            for (o = 0; o < got && !f_err; o += k) {
                k = got - o > sizeof(buf) ? (unsigned)sizeof(buf) : got - o;
                _fmemcpy(buf, rb + o, k);
                feed(0, buf, k);
            }
            left -= got;
        }
        _ffree(rb);
        return;
    }
#endif
    while (left && !f_err) {
        size_t n = fread(buf, 1, left > sizeof(buf) ? sizeof(buf) : (size_t)left, fp);
        if (!n) break;
        feed(0, buf, (unsigned)n);
        left -= n;
    }
}

static void fit_boot(Geo *g, uint32_t usize)
{
    int keep = g->b0;
    if (!usize || geo_bytes(g) == usize) return;
    g->b0 = 0;
    if (geo_bytes(g) == usize) {
        EPRINTF(stderr, "note: image has no boot track of its own; --boot ignored\n");
        return;
    }
    geo_set_boot(g, 128);
    if (g->b0 && geo_bytes(g) == usize) return;
    g->b0 = keep;
}

int main(int argc, char **argv)
{
    char const* v, *pos[2];
    int np = 0;
    char path[300], inner[100];
    FILE *fp;
    int i, is_zip, method = 0, bn;
    uint32_t usize = 0, csize = 0;
    char const* ext;

#ifdef __I86__
    _amblksiz = 512;
#endif
    args_slash(argc, argv);
    for (i = 1; i < argc; ++i) {
        char const* p = argv[i];
        if (p[0] == '-' && p[1] == '-') {
            if (strncmp(p, "--ext", 5) == 0) { if (!arg_value(argc, argv, &i, 5, &v)) return usage(); g_imgfmt = v; }
            else if (strcmp(p, "--dstep") == 0) hw_set_dstep(1);
            else if (strcmp(p, "--format") == 0) g_format = 1;
            else if (strcmp(p, "--verify") == 0) g_verify = 1;
            else if ((bn = parse_boot(p, &g_pseudo)) != 0) { if (bn > 0) g_boot = bn; }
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
            case 'd': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_dir = v; break;
#ifdef DSK_OPT_BOOT
            case '1': g_boot = 128; break;
            case 'n': break;
#endif
            case 'F': g_format = 1; break;
            case 'v': g_verify = 1; break;
            case 'e': if (!arg_value(argc, argv, &i, 2, &v)) return usage(); g_imgfmt = v; break;
            default: return usage();
            }
        } else if (np < 2) pos[np++] = p;
        else return usage();
    }
    if (np == 2) { g_in = pos[0]; g_drv = pos[1]; }
    else if (np == 1 && g_format) g_drv = pos[0];
    if (!g_drv || (!g_in && !g_format)) return usage();
    if (!dsk_drive_ok(g_drv)) return 1;

    if (g_fmtname) {
        hw_select(g_drv);
        dsk_drive_kind = hw_drive_kind();
        if (geo_preset(g_fmtname, &g_geo)) { EPRINTF(stderr, "error: unknown -f%s\n", g_fmtname); return 1; }
        g_have_geo = 1;
    } else if (g_b || g_t || g_s) {
        if (!(g_b && g_t && g_s)) { EPRINTF(stderr, "error: give -f or all of -b -t -s\n"); return 1; }
        g_geo.heads = 2;
        g_have_geo = 1;
    }
    if (g_have_geo) {
        if (g_b) g_geo.ss = g_b;
        if (g_t) g_geo.cyl = (g_t + 1) / 2;
        if (g_s) g_geo.spt = g_s;
        if (geo_check(&g_geo)) { EPRINTF(stderr, "error: bad geometry\n"); return 1; }
        geo_set_boot(&g_geo, g_boot);
    }

    if (!g_in) {
        int rc;
        if (!g_have_geo) { EPRINTF(stderr, "error: --format without an image needs -f or all of -b -t -s\n"); return 1; }
        if (g_da >= 0) hw_set_da(g_da);
        if (!hw_write_ok(&g_geo)) {
            EPRINTF(stderr, "error: writing 2D (80 track, low density) disks is not supported on this target\n");
            return 1;
        }
        if (hw_open(g_drv, &g_geo)) return 1;
        geo_print(&g_geo, "options");
        if (dsk_wprot_check(g_drv)) { hw_close(); return 1; }
        rc = fmt_all(&g_geo, g_pseudo);
        hw_close();
        if (rc) { EPRINTF(stderr, "failed\n"); return 1; }
        dsk_endline();
        printf("ok\n");
        return 0;
    }

    if (is_abs(g_in) || !*g_dir) strcpy(path, g_in);
    else {
        size_t n;
        strcpy(path, g_dir);
        n = strlen(path);
        if (path[n - 1] != '/' && path[n - 1] != '\\' && path[n - 1] != ':') strcat(path, "/");
        strcat(path, g_in);
    }
    if (!*path_ext(path) && g_imgfmt) {
        strcat(path, ".");
        strcat(path, g_imgfmt);
    }
    fp = fopen(path, "rb");
    if (!fp) { EPRINTF(stderr, "cannot open '%s'\n", path); return 1; }

    is_zip = ext_is(path, "zip");
    if (is_zip) {
        if (zip_open_read(fp, inner, sizeof(inner), &usize, &method, &csize)) {
            EPRINTF(stderr, "error: unsupported zip (deflate/store, single file)\n");
            return 1;
        }
        ext = path_ext(inner);
    } else {
        fseek(fp, 0L, SEEK_END);
        usize = (uint32_t)ftell(fp);
        fseek(fp, 0L, SEEK_SET);
        ext = path_ext(path);
    }
    if (g_imgfmt && !is_image_ext(ext)) ext = g_imgfmt;
    if (!stricmp(ext, "d88") || !stricmp(ext, "d77") || !stricmp(ext, "d11")) f_d88 = 1;
    else if (!stricmp(ext, "img")) f_d88 = 0;
    else { EPRINTF(stderr, "error: unknown image type '%s' (use --ext)\n", ext); return 1; }

    if (g_da >= 0) hw_set_da(g_da);

    f_auto = f_d88 && !g_have_geo;
    if (f_d88) {
        f_state = 0; f_need = D88_HDR;
        g_img.ss = 0;
    } else {
        if (g_have_geo) {
            g_img = g_geo;
            fit_boot(&g_img, usize);
            g_geo.b0 = g_img.b0;
            if (usize && geo_bytes(&g_img) != usize) {
                EPRINTF(stderr, "error: image size %lu does not match geometry (%lu)\n", (unsigned long)usize, (unsigned long)geo_bytes(&g_img));
                return 1;
            }
        } else if (!usize || geo_by_size(usize, &g_img)) {
            EPRINTF(stderr, "error: cannot tell format from size; give -f\n");
            return 1;
        }
        f_need = raw_ss(0);
    }

    tk_cap = f_d88 ? TRK_MAX : geo_trk_bytes(&g_img, g_pseudo);
    tk_data = dsk_trkbuf(tk_cap + 1024);
    if (!tk_data) { EPRINTF(stderr, "error: not enough memory for a track buffer\n"); return 1; }
    tk_tmp = tk_data + tk_cap;
    if (g_verify) vf_buf = dsk_trkbuf(tk_cap);

    if (is_zip && method == 8) {
        int rc = inflate_stream(fp, feed, 0);
        if (rc == -2) { EPRINTF(stderr, "error: not enough memory for the window of this zip; unzip it and give the image\n"); f_err = 1; }
        else if (rc && !f_err) { EPRINTF(stderr, "error: zip data broken\n"); f_err = 1; }
    } else {
        read_raw(fp, is_zip ? csize : usize);
    }
    fclose(fp);
    if (!f_err) flush_track();
    if (!f_err) write_queue();
    hw_close();
    if (f_err || g_errs) { EPRINTF(stderr, "failed\n"); return 1; }
    dsk_endline();
    printf("ok\n");
    return 0;
}
