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

#define MAXFAT   6
#define MAXROOT  8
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
static uint8_t  s_boot[1024];
static uint8_t  s_shim[FMSYS_SHIM];
static uint8_t  s_tboot[1024];
static uint8_t  s_fat[MAXFAT * 1024];
static uint8_t  s_root[MAXROOT * 1024];
static uint8_t  s_sec[1024];
static uint8_t  s_dummy[512];
static unsigned s_chain[2][MAXCLU];
static int      s_nchain[2];
static int      s_src, s_tgt;
static long     s_spc, s_fats, s_rent, s_total, s_spf;
static long     s_rsec, s_root0, s_data0, s_nclu0, s_nclu;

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

static int sec_rw(long k, uint8_t* buf, int wr)
{
    int t = (int)(k / 8), r = (int)(k % 8) + 1;
    return (wr ? hw_write(t / 2, t % 2, r, 1024, buf) : hw_read(t / 2, t % 2, r, 1024, buf)) ? -1 : 0;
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
    drv[0] = (char)s_src;
    drv[1] = ':';
    drv[2] = 0;
    hw_select(drv);
    if (fmsys_read(drv, s_boot, s_shim)) {
        char msg[96];
        sprintf(msg, "Drive %c: is not an FM-11 system disk", s_src);
        return fail(msg);
    }
    return 0;
}

static int open_target(void)
{
    char drv[3];
    char msg[96];
    Geo g;
    sprintf(msg, "Not able to SYS to drive %c: - not a 1024 byte 2HD disk", s_tgt);
    drv[0] = (char)s_tgt;
    drv[1] = ':';
    drv[2] = 0;
    hw_select(drv);
    if (hw_open(drv, 0)) return fail(msg);
    if (hw_probe(&g) || g.b0 || g.ss != 1024 || g.spt != 8 || g.cyl < 77
        || sec_rw(0L, s_tboot, 0) || get16(s_tboot, 0x0B) != 1024 || get16(s_tboot, 0x0E) != 1
        || get16(s_tboot, 0x18) != 8 || get16(s_tboot, 0x1A) != 2 || !s_tboot[0x10] || !s_tboot[0x0D]) {
        hw_close();
        return fail(msg);
    }
    s_spc = s_tboot[0x0D];
    s_fats = s_tboot[0x10];
    s_rent = (long)get16(s_tboot, 0x11);
    s_total = (long)get16(s_tboot, 0x13);
    s_spf = (long)get16(s_tboot, 0x16);
    s_rsec = (s_rent * 32 + 1023) / 1024;
    s_root0 = 1 + s_fats * s_spf;
    s_data0 = s_root0 + s_rsec;
    if (s_spf < 1 || s_spf > MAXFAT || s_rsec > MAXROOT || s_total < FMSYS_TOTAL || s_total > 77L * 16
        || ((s_total - s_data0) / s_spc + 2) * 3 / 2 + 2 > s_spf * 1024) {
        hw_close();
        return fail(msg);
    }
    s_nclu0 = (s_total - s_data0) / s_spc;
    s_nclu = (FMSYS_TOTAL - s_data0) / s_spc;
    return 0;
}

static int read_dirs(void)
{
    long i;
    for (i = 0; i < s_spf; ++i)
        if (sec_rw(1 + i, s_fat + i * 1024, 0)) return -1;
    for (i = 0; i < s_rsec; ++i)
        if (sec_rw(s_root0 + i, s_root + i * 1024, 0)) return -1;
    return 0;
}

static void free_chain(unsigned c, long maxc)
{
    long n;
    for (n = 0; c >= 2 && c < 0xFF8 && (long)c <= maxc && n <= maxc; ++n) {
        unsigned nx = fat12_get(s_fat, c);
        fat12_set(s_fat, c, 0);
        c = nx;
    }
}

static int alloc_file(int i, unsigned first, unsigned last)
{
    unsigned long cb = (unsigned long)s_spc * 1024UL;
    unsigned n = (unsigned)((s_sys[i].size + cb - 1) / cb);
    unsigned k, c = first, prev = 0;
    if (n > MAXCLU) return -1;
    for (k = 0; k < n; ++k) {
        while (c <= last && fat12_get(s_fat, c)) ++c;
        if (c > last) return -1;
        fat12_set(s_fat, c, 0xFFF);
        if (prev) fat12_set(s_fat, prev, c);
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
    long c, maxc = s_nclu0 + 1;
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
    for (c = s_nclu + 2; c <= s_nclu0 + 1; ++c) {
        unsigned v = fat12_get(s_fat, (unsigned)c);
        if (v && v != 0xFF7) return fail(noroom);
        fat12_set(s_fat, (unsigned)c, 0xFF7);
    }
    n3 = (int)((2 + s_spc - 1) / s_spc);
    if (n3 > s_nclu) return fail(noroom);
    for (c = 2; c < 2 + n3; ++c)
        if (fat12_get(s_fat, (unsigned)c)) return fail(noroom);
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
    fmsys_bpb(s_boot, s_tboot);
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
                off = ((unsigned long)k * (unsigned long)s_spc + (unsigned long)j) * 1024UL;
                memset(s_sec, 0, sizeof(s_sec));
                if (off < s_sys[i].size) {
                    unsigned n = s_sys[i].size - off > 1024UL ? 1024U : (unsigned)(s_sys[i].size - off);
                    _fmemcpy(s_sec, at(s_sys[i].seg, off), n);
                }
                if (sec_rw(ls, s_sec, 1)) return -1;
            }
    }
    return 0;
}

static int write_all(void)
{
    long i, k;
    if (write_data()) return -1;
    for (k = 0; k < s_fats; ++k)
        for (i = 0; i < s_spf; ++i)
            if (sec_rw(1 + k * s_spf + i, s_fat + i * 1024, 1)) return -1;
    for (i = 0; i < s_rsec; ++i)
        if (sec_rw(s_root0 + i, s_root + i * 1024, 1)) return -1;
    return fmsys_write(s_boot, s_shim);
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
        sprintf(msg, "Not able to SYS to drive %c: - read error", s_tgt);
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
