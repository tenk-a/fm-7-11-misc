/* sys.c: SYS for the FM-11 port of MS-DOS (direct FDC, IO.SYS MSDOS.SYS) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <ctype.h>
#include <dos.h>
#include <i86.h>
#include <io.h>
#include <fcntl.h>
#include <malloc.h>
#include "dsk.h"

#define MAXFAT   12
#define MAXROOT  16
#define MAXCLU   640

typedef struct SysFile {
    char const*   name;
    unsigned      seg;
    unsigned long size;
    unsigned      date;
    unsigned      time;
} SysFile;

static SysFile s_sys[2] = { { "IO.SYS" }, { "MSDOS.SYS" } };
static char     s_dir[40];
static uint8_t  s_btrk[3328];
static uint8_t  s_trk1[8192];
static uint8_t  s_last[8192];
static uint8_t  s_ls0[512];
static uint8_t  s_tls0[512];
static uint8_t  s_fat[MAXFAT * 512];
static uint8_t  s_root[MAXROOT * 512];
static uint8_t  s_piece[512];
static uint8_t  s_half[1024];
static uint8_t  s_dummy[512];
static unsigned s_chain[2][MAXCLU];
static int      s_nchain[2];
static Geo      s_sg, s_tg;
static int      s_src, s_tgt, s_have_last;
static long     s_lspt, s_full, s_spc, s_resv, s_fats, s_rent, s_total, s_spf;
static long     s_rsec, s_root0, s_data0, s_ntotal, s_nclu0, s_nclu, s_stotal;

static int drive_is_2hd(int dn)
{
    union REGS r;
    memset(&r, 0, sizeof(r));
    r.h.ah = 8;
    r.h.dl = (uint8_t)dn;
    int86(0x13, &r, &r);
    if (r.x.cflag || r.h.ah) return 0;
    return r.h.bl == 4;
}

static unsigned get16(uint8_t const* b, int o)
{
    return (unsigned)(b[o] | (b[o + 1] << 8));
}

static void put16(uint8_t* b, int o, unsigned v)
{
    b[o] = (uint8_t)v;
    b[o + 1] = (uint8_t)(v >> 8);
}

static int fail(char const* msg)
{
    fputs(msg, stdout);
    fputs("\n", stdout);
    return 1;
}

static int phys(int wr, int c, int h, int r, int ss, uint8_t* buf)
{
    int rc = wr ? hw_write(c, h, r, ss, buf) : hw_read(c, h, r, ss, buf);
    return rc ? -1 : 0;
}

static int ls_rw(Geo const* g, long k, uint8_t* buf, int wr)
{
    long o, tb;
    int i, t, off, c, h, r, half;
    if (k == 0) {
        for (i = 0; i < 4; ++i)
            if (phys(wr, 0, 0, i + 1, 128, buf + i * 128)) return -1;
        return 0;
    }
    o = (k - 1) * 512L;
    tb = (long)g->spt * g->ss;
    t = 2 + (int)(o / tb);
    off = (int)(o % tb);
    if (t > 153) return -1;
    c = t / 2;
    h = t % 2;
    r = off / g->ss + 1;
    if (g->ss == 256) {
        for (i = 0; i < 2; ++i)
            if (phys(wr, c, h, r + i, 256, buf + i * 256)) return -1;
    } else if (g->ss == 512) {
        if (phys(wr, c, h, r, 512, buf)) return -1;
    } else {
        half = off % 1024;
        if (phys(0, c, h, r, 1024, s_half)) return -1;
        if (wr) {
            memcpy(s_half + half, buf, 512);
            if (phys(1, c, h, r, 1024, s_half)) return -1;
        } else {
            memcpy(buf, s_half + half, 512);
        }
    }
    return 0;
}

static int ls_read(Geo const* g, long k, uint8_t* buf)
{
    return ls_rw(g, k, buf, 0);
}

static int ls_write(Geo const* g, long k, uint8_t const* buf)
{
    return ls_rw(g, k, (uint8_t*)buf, 1);
}

static unsigned fat_get(unsigned c)
{
    unsigned o = c * 3 / 2;
    unsigned v = (unsigned)(s_fat[o] | (s_fat[o + 1] << 8));
    return (c & 1) ? v >> 4 : v & 0xFFF;
}

static void fat_set(unsigned c, unsigned val)
{
    unsigned o = c * 3 / 2;
    unsigned v = (unsigned)(s_fat[o] | (s_fat[o + 1] << 8));
    if (c & 1)
        v = (v & 0x000F) | (val << 4);
    else
        v = (v & 0xF000) | (val & 0xFFF);
    s_fat[o] = (uint8_t)v;
    s_fat[o + 1] = (uint8_t)(v >> 8);
}

static char __far* at(unsigned seg, unsigned long off)
{
    return (char __far*)MK_FP(seg + (unsigned)(off >> 4), (unsigned)(off & 15));
}

static void free_sys(void)
{
    int i;
    for (i = 0; i < 2; ++i) {
        if (s_sys[i].seg) _dos_freemem(s_sys[i].seg);
        s_sys[i].seg = 0;
    }
}

static int parse_args(int argc, char **argv)
{
    char const* p;
    union REGS r;
    char const* rest;
    size_t n;
    if (argc < 2) return fail("Required parameter missing");
    if (argc > 3) return fail("Invalid parameter");
    p = argv[argc - 1];
    if (strlen(p) != 2 || p[1] != ':' || !isalpha((unsigned char)p[0])) return fail("Invalid parameter");
    s_tgt = toupper((unsigned char)p[0]);
    if (argc == 3) {
        p = argv[1];
        if (strlen(p) < 2 || p[1] != ':' || !isalpha((unsigned char)p[0])) return fail("Invalid parameter");
        s_src = toupper((unsigned char)p[0]);
        rest = p + 2;
        n = strlen(rest);
        while (n && rest[n - 1] == '\\') --n;
        if (n + 4 >= sizeof(s_dir)) return fail("Invalid parameter");
        s_dir[0] = (char)s_src;
        s_dir[1] = ':';
        if (!n) {
            s_dir[2] = '\\';
            s_dir[3] = 0;
        } else {
            memcpy(s_dir + 2, rest, n);
            s_dir[2 + n] = '\\';
            s_dir[3 + n] = 0;
        }
    } else {
        memset(&r, 0, sizeof(r));
        r.x.ax = 0x3305;
        intdos(&r, &r);
        s_src = r.h.dl ? 'A' + r.h.dl - 1 : 0;
        if (s_src < 'A' || s_src > 'D') return fail("Invalid drive specification");
        s_dir[0] = (char)s_src;
        s_dir[1] = ':';
        s_dir[2] = '\\';
        s_dir[3] = 0;
    }
    if (s_tgt < 'A' || s_tgt > 'D' || s_src < 'A' || s_src > 'D' || s_tgt == s_src
        || !drive_is_2hd(s_tgt - 'A'))
        return fail("Invalid drive specification");
    return 0;
}

static int load_files(void)
{
    int i;
    char path[64];
    for (i = 0; i < 2; ++i) {
        int h;
        long sz;
        unsigned long off;
        sprintf(path, "%s%s", s_dir, s_sys[i].name);
        if (_dos_open(path, O_RDONLY, &h)) return fail("Invalid path or System files not found");
        sz = lseek(h, 0L, SEEK_END);
        lseek(h, 0L, SEEK_SET);
        if (sz <= 0 || sz > 0x9FFF0L) {
            _dos_close(h);
            return fail("Invalid path or System files not found");
        }
        s_sys[i].size = (unsigned long)sz;
        s_sys[i].seg = 0;
        if (_dos_allocmem((unsigned)((sz + 15) >> 4), &s_sys[i].seg)) {
            s_sys[i].seg = 0;
            _dos_close(h);
            return fail("Insufficient memory for system transfer");
        }
        for (off = 0; off < s_sys[i].size; ) {
            unsigned n = s_sys[i].size - off > 32768UL ? 32768U : (unsigned)(s_sys[i].size - off), got = 0;
            if (_dos_read(h, at(s_sys[i].seg, off), n, &got) || got != n) {
                _dos_close(h);
                return fail("Invalid path or System files not found");
            }
            off += n;
        }
        _dos_getftime(h, &s_sys[i].date, &s_sys[i].time);
        _dos_close(h);
    }
    return 0;
}

static int read_source(void)
{
    char drv[3];
    char msg[96];
    int r;
    sprintf(msg, "Drive %c: is not an FM-11 system disk", s_src);
    drv[0] = (char)s_src;
    drv[1] = ':';
    drv[2] = 0;
    hw_select(drv);
    if (hw_open(drv, 0)) return fail(msg);
    if (hw_probe(&s_sg) || s_sg.b0 != 128 || s_sg.cyl != 77) {
        hw_close();
        return fail(msg);
    }
    s_lspt = (long)s_sg.spt * s_sg.ss / 512;
    s_full = 1 + 152 * s_lspt;
    if (ls_read(&s_sg, 0L, s_ls0)
        || (s_ls0[0] != 0xEB && s_ls0[0] != 0xE9) || get16(s_ls0, 0x0B) != 512
        || s_ls0[0x15] != 0xF9 || (long)get16(s_ls0, 0x18) != s_lspt) {
        hw_close();
        return fail(msg);
    }
    s_stotal = (long)get16(s_ls0, 0x13);
    for (r = 1; r <= 26; ++r)
        if (hw_read(0, 0, r, 128, s_btrk + (r - 1) * 128)) goto bad;
    for (r = 1; r <= s_sg.spt; ++r)
        if (hw_read(0, 1, r, s_sg.ss, s_trk1 + (r - 1) * s_sg.ss)) goto bad;
    s_have_last = s_stotal < s_full;
    if (s_have_last)
        for (r = 1; r <= s_sg.spt; ++r)
            if (hw_read(76, 1, r, s_sg.ss, s_last + (r - 1) * s_sg.ss)) goto bad;
    hw_close();
    return 0;
bad:
    hw_close();
    return fail(msg);
}

static int open_target(void)
{
    char drv[3];
    char msg[96];
    long maxtot;
    sprintf(msg, "Not able to SYS to drive %c: - not an FM-11 disk", s_tgt);
    drv[0] = (char)s_tgt;
    drv[1] = ':';
    drv[2] = 0;
    hw_select(drv);
    if (hw_open(drv, 0)) return fail(msg);
    if (hw_probe(&s_tg) || s_tg.b0 != 128 || s_tg.cyl != 77) {
        hw_close();
        return fail(msg);
    }
    if (ls_read(&s_tg, 0L, s_tls0) || get16(s_tls0, 0x0B) != 512
        || (long)get16(s_tls0, 0x18) != (long)s_tg.spt * s_tg.ss / 512
        || !s_tls0[0x10] || !s_tls0[0x0D]) {
        hw_close();
        return fail(msg);
    }
    if (s_tg.ss != s_sg.ss) {
        hw_close();
        sprintf(msg, "Not able to SYS to drive %c: - its sector size differs from the system disk", s_tgt);
        return fail(msg);
    }
    s_spc = s_tls0[0x0D];
    s_resv = (long)get16(s_tls0, 0x0E);
    s_fats = s_tls0[0x10];
    s_rent = (long)get16(s_tls0, 0x11);
    s_total = (long)get16(s_tls0, 0x13);
    s_spf = (long)get16(s_tls0, 0x16);
    s_rsec = (s_rent * 32 + 511) / 512;
    s_root0 = s_resv + s_fats * s_spf;
    s_data0 = s_root0 + s_rsec;
    s_ntotal = s_stotal < s_full ? s_stotal : s_total;
    maxtot = s_ntotal > s_total ? s_ntotal : s_total;
    if (s_spf < 1 || s_spf > MAXFAT || s_rsec > MAXROOT || s_resv < 1 || s_total > s_full
        || s_data0 >= s_total || s_data0 >= s_ntotal
        || ((maxtot - s_data0) / s_spc + 2) * 3 / 2 + 2 > s_spf * 512) {
        hw_close();
        return fail(msg);
    }
    s_nclu0 = (s_total - s_data0) / s_spc;
    s_nclu = (s_ntotal - s_data0) / s_spc;
    return 0;
}

static int read_dirs(void)
{
    long i;
    for (i = 0; i < s_spf; ++i)
        if (ls_read(&s_tg, s_resv + i, s_fat + i * 512)) return -1;
    for (i = 0; i < s_rsec; ++i)
        if (ls_read(&s_tg, s_root0 + i, s_root + i * 512)) return -1;
    return 0;
}

static void free_chain(unsigned c, long maxc)
{
    long n;
    for (n = 0; c >= 2 && c < 0xFF8 && (long)c <= maxc && n <= maxc; ++n) {
        unsigned nx = fat_get(c);
        fat_set(c, 0);
        c = nx;
    }
}

static int alloc_file(int i, unsigned first, unsigned last)
{
    unsigned long cb = (unsigned long)s_spc * 512UL;
    unsigned n = (unsigned)((s_sys[i].size + cb - 1) / cb);
    unsigned k, c = first, prev = 0;
    if (n > MAXCLU) return -1;
    for (k = 0; k < n; ++k) {
        while (c <= last && fat_get(c)) ++c;
        if (c > last) return -1;
        fat_set(c, 0xFFF);
        if (prev) fat_set(prev, c);
        s_chain[i][k] = c;
        prev = c;
        ++c;
    }
    s_nchain[i] = (int)n;
    return 0;
}

static int plan(void)
{
    static char const* const names[2] = { "IO      SYS", "MSDOS   SYS" };
    char const* noroom = "No room for system on destination disk";
    int i, j, is_sys[2], n3;
    long c, maxc = (s_nclu0 > s_nclu ? s_nclu0 : s_nclu) + 1;
    uint8_t* e;
    for (i = 0; i < 2; ++i) {
        e = s_root + i * 32;
        is_sys[i] = memcmp(e, names[i], 11) == 0;
        if (is_sys[i]) free_chain(get16(e, 0x1A), maxc);
    }
    for (i = 0; i < 2; ++i) {
        e = s_root + i * 32;
        if (is_sys[i] || e[0] == 0x00 || e[0] == 0xE5) continue;
        for (j = 2; j < s_rent; ++j)
            if (s_root[j * 32] == 0x00 || s_root[j * 32] == 0xE5) break;
        if (j >= s_rent) return fail(noroom);
        memcpy(s_root + j * 32, e, 32);
    }
    if (s_ntotal < s_total) {
        for (c = s_nclu + 2; c <= s_nclu0 + 1; ++c)
            if (fat_get((unsigned)c)) return fail(noroom);
    }
    n3 = (int)((3 + s_spc - 1) / s_spc);
    if (n3 > s_nclu) return fail(noroom);
    for (c = 2; c < 2 + n3; ++c)
        if (fat_get((unsigned)c)) return fail(noroom);
    if (alloc_file(0, 2, (unsigned)(s_nclu + 1))) return fail(noroom);
    if (alloc_file(1, 2, (unsigned)(s_nclu + 1))) return fail(noroom);
    for (i = 0; i < 2; ++i) {
        e = s_root + i * 32;
        memset(e, 0, 32);
        memcpy(e, names[i], 11);
        e[0x0B] = 0x07;
        put16(e, 0x16, s_sys[i].time);
        put16(e, 0x18, s_sys[i].date);
        put16(e, 0x1A, s_chain[i][0]);
        put16(e, 0x1C, (unsigned)s_sys[i].size);
        put16(e, 0x1E, (unsigned)(s_sys[i].size >> 16));
    }
    for (i = 0; i < 2; ++i) {
        memcpy(s_btrk + i * 512 + 0x0B, s_tls0 + 0x0B, 0x3E - 0x0B);
        put16(s_btrk, i * 512 + 0x13, (unsigned)s_ntotal);
    }
    return 0;
}

static int write_data(void)
{
    int i, k, j;
    unsigned long off;
    for (i = 0; i < 2; ++i) {
        for (k = 0; k < s_nchain[i]; ++k)
            for (j = 0; j < s_spc; ++j) {
                long ls = s_data0 + (long)(s_chain[i][k] - 2) * s_spc + j;
                off = ((unsigned long)k * (unsigned long)s_spc + (unsigned long)j) * 512UL;
                memset(s_piece, 0, sizeof(s_piece));
                if (off < s_sys[i].size) {
                    unsigned n = s_sys[i].size - off > 512UL ? 512U : (unsigned)(s_sys[i].size - off);
                    _fmemcpy(s_piece, at(s_sys[i].seg, off), n);
                }
                if (ls_write(&s_tg, ls, s_piece)) return -1;
            }
    }
    return 0;
}

static int write_all(void)
{
    long i, k;
    int r;
    if (write_data()) return -1;
    for (k = 0; k < s_fats; ++k)
        for (i = 0; i < s_spf; ++i)
            if (ls_write(&s_tg, s_resv + k * s_spf + i, s_fat + i * 512)) return -1;
    for (i = 0; i < s_rsec; ++i)
        if (ls_write(&s_tg, s_root0 + i, s_root + i * 512)) return -1;
    for (r = 1; r <= s_tg.spt; ++r)
        if (hw_write(0, 1, r, s_tg.ss, s_trk1 + (r - 1) * s_tg.ss)) return -1;
    if (s_have_last)
        for (r = 1; r <= s_tg.spt; ++r)
            if (hw_write(76, 1, r, s_tg.ss, s_last + (r - 1) * s_tg.ss)) return -1;
    for (r = 1; r <= 26; ++r)
        if (hw_write(0, 0, r, 128, s_btrk + (r - 1) * 128)) return -1;
    return 0;
}

static void touch_drive(int dn)
{
    union REGS r;
    struct SREGS s;
    memset(&r, 0, sizeof(r));
    segread(&s);
    s.es = s.ds;
    r.h.ah = 2;
    r.h.al = 1;
    r.h.ch = 0;
    r.h.cl = 1;
    r.h.dh = 0;
    r.h.dl = (uint8_t)dn;
    r.x.bx = (unsigned)s_dummy;
    int86x(0x13, &r, &r, &s);
}

int sys_run(int argc, char **argv)
{
    union REGS r;
    int rc;
    rc = parse_args(argc, argv);
    if (rc) return 1;
    if (load_files()) {
        free_sys();
        return 1;
    }
    if (read_source()) return 1;
    if (open_target()) return 1;
    if (read_dirs()) {
        char msg[96];
        hw_close();
        sprintf(msg, "Not able to SYS to drive %c: - not an FM-11 disk", s_tgt);
        return fail(msg);
    }
    if (plan()) {
        hw_close();
        return 1;
    }
    if (write_all()) {
        hw_close();
        return fail("Write failure, diskette unusable");
    }
    hw_close();
    memset(&r, 0, sizeof(r));
    r.h.ah = 0x0D;
    intdos(&r, &r);
    touch_drive(s_tgt - 'A');
    fputs("System transferred\n", stdout);
    return 0;
}
