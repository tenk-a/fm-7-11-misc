/* format.c: MS-DOS style FORMAT for the FM-11 port (direct FDC, /S /V /F) */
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

#define KIND_NONE 0
#define KIND_2D   1
#define KIND_2HD  2

typedef struct SysFile {
    char const*   name;
    unsigned      seg;
    unsigned long size;
    unsigned      date;
    unsigned      time;
} SysFile;

static SysFile s_sys[3] = { { "IO.SYS" }, { "MSDOS.SYS" }, { "COMMAND.COM" } };
static uint8_t s_btrk[3328];
static uint8_t s_trk1[8192];
static uint8_t s_last[8192];
static Geo     s_geo;
static int     s_letter, s_kind, s_do_sys, s_have_v, s_sysdrv, s_backup;
static char    s_label[16];
static char    s_fsize[32];

static int drive_kind(int dn)
{
    union REGS r;
    memset(&r, 0, sizeof(r));
    r.h.ah = 8;
    r.h.dl = (uint8_t)dn;
    int86(0x13, &r, &r);
    if (r.x.cflag || r.h.ah) return KIND_NONE;
    if (r.h.bl == 4) return KIND_2HD;
    if (r.h.bl == 1) return KIND_2D;
    return KIND_NONE;
}

static int get_key(void)
{
    union REGS r;
    memset(&r, 0, sizeof(r));
    r.h.ah = 8;
    intdos(&r, &r);
    return r.h.al;
}

static void wait_enter(void)
{
    while (get_key() != 0x0D)
        ;
}

static int label_ok(char const* s)
{
    size_t i, n = strlen(s);
    if (n > 11) return 0;
    for (i = 0; i < n; ++i) {
        unsigned char c = (unsigned char)s[i];
        if (c < 0x20 || strchr("*?/\\|.,;:+=<>[]()&^\"", c)) return 0;
    }
    return 1;
}

static int size_ok(void)
{
    static char const* const hd[] = { "1200", "1.2", "1232", "1.25", "1250" };
    char t[32];
    size_t n;
    int i;
    strcpy(t, s_fsize);
    for (i = 0; t[i]; ++i) t[i] = (char)toupper((unsigned char)t[i]);
    n = strlen(t);
    if (n && t[n - 1] == 'B') t[--n] = 0;
    if (n && (t[n - 1] == 'K' || t[n - 1] == 'M')) t[--n] = 0;
    if (s_kind == KIND_2D)
        return strcmp(t, "320") == 0;
    for (i = 0; i < 5; ++i)
        if (strcmp(t, hd[i]) == 0) return 1;
    return 0;
}

static int do_switch(char const* seg)
{
    if (stricmp(seg, "BACKUP") == 0) {
        s_backup = 1;
        return 0;
    }
    switch (toupper((unsigned char)seg[0])) {
    case 'S':
        if (seg[1]) break;
        s_do_sys = 1;
        return 0;
    case 'V':
        if (!seg[1] || (seg[1] == ':' && !seg[2])) return 0;
        if (seg[1] != ':') break;
        if (!label_ok(seg + 2)) {
            fputs("Invalid characters in volume label\n", stdout);
            return 4;
        }
        strcpy(s_label, seg + 2);
        s_have_v = 1;
        return 0;
    case 'F':
        if (seg[1] != ':' || !seg[2] || strlen(seg + 2) >= sizeof(s_fsize)) break;
        strcpy(s_fsize, seg + 2);
        return 0;
    case 'B':
    case '1':
    case '4':
    case '8':
    case 'T':
    case 'N':
        fputs("Parameters not supported\n", stdout);
        return 4;
    default:
        break;
    }
    printf("Invalid switch - /%c\n", seg[0] ? seg[0] : ' ');
    return 4;
}

static int parse_args(int argc, char **argv)
{
    int i, rc;
    char seg[64];
    for (i = 1; i < argc; ++i) {
        char const* p = argv[i];
        if (*p != '/') {
            char const* q = strchr(p, '/');
            size_t n = q ? (size_t)(q - p) : strlen(p);
            if (s_letter || n != 2 || p[1] != ':' || !isalpha((unsigned char)p[0])) {
                fputs("Invalid parameter\n", stdout);
                return 4;
            }
            s_letter = toupper((unsigned char)p[0]);
            p += n;
        }
        while (*p == '/') {
            char const* q = strchr(p + 1, '/');
            size_t n = q ? (size_t)(q - p - 1) : strlen(p + 1);
            if (n >= sizeof(seg)) n = sizeof(seg) - 1;
            memcpy(seg, p + 1, n);
            seg[n] = 0;
            rc = do_switch(seg);
            if (rc) return rc;
            p = q ? q : p + 1 + strlen(p + 1);
        }
    }
    return 0;
}

static void set_geo(void)
{
    memset(&s_geo, 0, sizeof(s_geo));
    s_geo.heads = 2;
    if (s_kind == KIND_2HD) {
        s_geo.cyl = 77;
        s_geo.spt = 8;
        s_geo.ss = 1024;
        if (s_do_sys) geo_set_boot(&s_geo, 128);
    } else {
        s_geo.cyl = 40;
        s_geo.spt = 16;
        s_geo.ss = 256;
    }
}

static char __far* at(unsigned seg, unsigned long off)
{
    return (char __far*)MK_FP(seg + (unsigned)(off >> 4), (unsigned)(off & 15));
}

static void free_sys(void)
{
    int i;
    for (i = 0; i < 3; ++i) {
        if (s_sys[i].seg) _dos_freemem(s_sys[i].seg);
        s_sys[i].seg = 0;
    }
}

static int load_sys(void)
{
    int i;
    char path[32];
    for (;;) {
        int missing = 0;
        free_sys();
        for (i = 0; i < 3 && !missing; ++i) {
            int h;
            long sz;
            unsigned long off;
            sprintf(path, "%c:\\%s", s_sysdrv + 'A', s_sys[i].name);
            if (_dos_open(path, O_RDONLY, &h)) {
                missing = 1;
                break;
            }
            sz = lseek(h, 0L, SEEK_END);
            lseek(h, 0L, SEEK_SET);
            if (sz <= 0 || sz > 0x9FFF0L) {
                _dos_close(h);
                free_sys();
                return -1;
            }
            s_sys[i].size = (unsigned long)sz;
            s_sys[i].seg = 0;
            if (_dos_allocmem((unsigned)((sz + 15) >> 4), &s_sys[i].seg)) {
            s_sys[i].seg = 0;
                _dos_close(h);
                free_sys();
                return -1;
            }
            for (off = 0; off < s_sys[i].size; ) {
                unsigned n = s_sys[i].size - off > 32768UL ? 32768U : (unsigned)(s_sys[i].size - off), got = 0;
                if (_dos_read(h, at(s_sys[i].seg, off), n, &got) || got != n) {
                    missing = 1;
                    break;
                }
                off += n;
            }
            if (!missing) _dos_getftime(h, &s_sys[i].date, &s_sys[i].time);
            _dos_close(h);
        }
        if (!missing) return 0;
        printf("Insert DOS disk in drive %c:\nand press ENTER when ready...", s_sysdrv + 'A');
        wait_enter();
        printf("\n\n");
    }
}

static int read_boot_areas(void)
{
    int r;
    char drv[3];
    drv[0] = (char)(s_sysdrv + 'A');
    drv[1] = ':';
    drv[2] = 0;
    set_geo();
    if (hw_open(drv, &s_geo)) return -1;
    for (r = 1; r <= 26; ++r)
        if (hw_read(0, 0, r, 128, s_btrk + (r - 1) * 128)) goto bad;
    for (r = 1; r <= 8; ++r)
        if (hw_read(0, 1, r, 1024, s_trk1 + (r - 1) * 1024)) goto bad;
    for (r = 1; r <= 8; ++r)
        if (hw_read(76, 1, r, 1024, s_last + (r - 1) * 1024)) goto bad;
    hw_close();
    if ((s_btrk[0] != 0xEB && s_btrk[0] != 0xE9) || (s_btrk[0x0B] | (s_btrk[0x0C] << 8)) != 512
        || (s_btrk[0x18] | (s_btrk[0x19] << 8)) != 16 || s_btrk[0x15] != 0xF9)
        return -1;
    return 0;
bad:
    hw_close();
    return -1;
}

static int collect_sys(void)
{
    union REGS r;
    int rc;
    memset(&r, 0, sizeof(r));
    r.x.ax = 0x3305;
    intdos(&r, &r);
    s_sysdrv = r.h.dl - 1;
    if (s_sysdrv < 0 || s_sysdrv > 3 || drive_kind(s_sysdrv) != KIND_2HD) {
        fputs("Cannot find System Files\n", stdout);
        return 4;
    }
    rc = load_sys();
    if (rc) {
        fputs("Insufficient memory for system transfer\n", stdout);
        return 4;
    }
    rc = read_boot_areas();
    if (rc) {
        fputs("System disk is not a 1024 byte FM-11 system disk\n", stdout);
        return 4;
    }
    return 0;
}

static void new_serial(void)
{
    struct dosdate_t d;
    struct dostime_t t;
    unsigned hi, lo;
    _dos_getdate(&d);
    _dos_gettime(&t);
    hi = (unsigned)(((t.second << 8) | t.hsecond) + ((d.month << 8) | d.day));
    lo = (unsigned)(((t.hour << 8) | t.minute) + d.year);
    dsk_fs_serial = ((uint32_t)hi << 16) | lo;
    if (!dsk_fs_serial) dsk_fs_serial = 1;
}

static int write_boot_areas(void)
{
    int r;
    for (r = 5; r <= 26; ++r)
        if (hw_write(0, 0, r, 128, s_btrk + (r - 1) * 128)) return -1;
    for (r = 1; r <= 8; ++r)
        if (hw_write(0, 1, r, 1024, s_trk1 + (r - 1) * 1024)) return -1;
    if ((unsigned)(s_btrk[0x13] | (s_btrk[0x14] << 8)) < 2433U)
        for (r = 1; r <= 8; ++r)
            if (hw_write(76, 1, r, 1024, s_last + (r - 1) * 1024)) return -1;
    return 0;
}

static int copy_sys(void)
{
    int i;
    union REGS r;
    memset(&r, 0, sizeof(r));
    r.h.ah = 0x0D;
    intdos(&r, &r);
    for (i = 0; i < 3; ++i) {
        int h;
        char path[32];
        unsigned long off;
        sprintf(path, "%c:\\%s", s_letter, s_sys[i].name);
        if (_dos_creat(path, _A_NORMAL, &h)) return -1;
        for (off = 0; off < s_sys[i].size; ) {
            unsigned n = s_sys[i].size - off > 32768UL ? 32768U : (unsigned)(s_sys[i].size - off), put = 0;
            if (_dos_write(h, at(s_sys[i].seg, off), n, &put) || put != n) {
                _dos_close(h);
                return -1;
            }
            off += n;
        }
        if (_dos_setftime(h, s_sys[i].date, s_sys[i].time)) {
            _dos_close(h);
            return -1;
        }
        _dos_close(h);
        if (i < 2 && _dos_setfileattr(path, _A_RDONLY | _A_HIDDEN | _A_SYSTEM)) return -1;
    }
    return 0;
}

static void make_label(char const* lab)
{
    char name[16], path[32];
    int h;
    size_t i, n = strlen(lab);
    if (!n) return;
    for (i = 0; i < n; ++i) name[i] = (char)toupper((unsigned char)lab[i]);
    name[n] = 0;
    if (n > 8) {
        memmove(name + 9, name + 8, n - 8 + 1);
        name[8] = '.';
    }
    sprintf(path, "%c:\\%s", s_letter, name);
    if (!_dos_creat(path, _A_VOLID, &h))
        _dos_close(h);
}

static void ask_label(void)
{
    for (;;) {
        union REGS r;
        uint8_t buf[14];
        char lab[16];
        int n;
        printf("\nVolume label (11 characters, ENTER for none)? ");
        fflush(stdout);
        memset(buf, 0, sizeof(buf));
        buf[0] = 12;
        memset(&r, 0, sizeof(r));
        r.h.ah = 0x0A;
        r.x.dx = (unsigned)buf;
        intdos(&r, &r);
        printf("\n");
        n = buf[1];
        memcpy(lab, buf + 2, (size_t)n);
        lab[n] = 0;
        if (label_ok(lab)) {
            make_label(lab);
            return;
        }
        fputs("Invalid characters in volume label\n", stdout);
    }
}

static void print_stats(void)
{
    struct diskfree_t df;
    unsigned long cl, used = 0;
    int i;
    printf("\n");
    if (_dos_getdiskfree((unsigned)(s_letter - 'A' + 1), &df)) {
        fputs("Error reading directory\n", stdout);
    } else {
        cl = (unsigned long)df.sectors_per_cluster * df.bytes_per_sector;
        printf("%10lu bytes total disk space\n", (unsigned long)df.total_clusters * cl);
        if (s_do_sys) {
            for (i = 0; i < 3; ++i)
                used += (s_sys[i].size + cl - 1) / cl * cl;
            printf("%10lu bytes used by system\n", used);
        }
        printf("%10lu bytes available on disk\n", (unsigned long)df.avail_clusters * cl);
        printf("\n");
        printf("%10lu bytes in each allocation unit\n", cl);
        printf("%10lu allocation units available on disk\n", (unsigned long)df.avail_clusters);
        printf("\n");
        printf("Volume Serial Number is %04X-%04X\n", (unsigned)(dsk_fs_serial >> 16), (unsigned)(dsk_fs_serial & 0xFFFF));
    }
    printf("\n");
}

static void touch_drive(int dn)
{
    static uint8_t dummy[512];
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
    r.x.bx = (unsigned)dummy;
    int86x(0x13, &r, &r, &s);
}

static int format_pass(void)
{
    char drv[3];
    int t, tracks, rc;
    if (!s_backup) {
        printf("Insert new diskette for drive %c:\nand press ENTER when ready...", s_letter);
        fflush(stdout);
        wait_enter();
        printf("\n\n");
    }
    drv[0] = (char)s_letter;
    drv[1] = ':';
    drv[2] = 0;
    set_geo();
    new_serial();
    if (hw_open(drv, &s_geo)) {
        fputs("Invalid media or Track 0 bad - disk unusable\n", stdout);
        return -1;
    }
    tracks = s_geo.cyl * 2;
    for (t = 0; t < tracks; ++t) {
        if (trk_format(&s_geo, t / 2, t % 2, 0) < 0) {
            printf("\n%s\n", t == 0 ? "Invalid media or Track 0 bad - disk unusable" : "Format terminated");
            hw_close();
            return -1;
        }
        printf("\r%d percent of disk formatted", (t + 1) * 100 / tracks);
        fflush(stdout);
    }
    if (s_do_sys) rc = fs_fm11(&s_geo, s_btrk);
    else if (s_kind == KIND_2HD) rc = fs_plain(&s_geo);
    else rc = fs_fm11(&s_geo, 0);
    if (rc) {
        printf("\nError writing FAT\n");
        hw_close();
        return -1;
    }
    if (s_do_sys && write_boot_areas()) {
        printf("\nUnable to write BOOT\n");
        hw_close();
        return -1;
    }
    hw_close();
    printf("\r%-40s\n", "Format complete");
    if (s_do_sys) {
        touch_drive(s_letter - 'A');
        if (copy_sys()) {
            printf("Error writing directory\n");
            return -1;
        }
        printf("System transferred\n");
    }
    if (s_have_v) make_label(s_label);
    else ask_label();
    print_stats();
    return 0;
}

int main(int argc, char **argv)
{
    int rc, ok, key;
    rc = parse_args(argc, argv);
    if (rc) return rc;
    if (!s_letter) {
        fputs("Required parameter missing\n", stdout);
        return 4;
    }
    s_kind = (s_letter >= 'A' && s_letter <= 'D') ? drive_kind(s_letter - 'A') : KIND_NONE;
    if (s_kind == KIND_NONE) {
        printf("Format not supported on drive %c:\n", s_letter);
        return 4;
    }
    if (s_fsize[0] && !size_ok()) {
        fputs("Parameters not supported by drive\n", stdout);
        return 4;
    }
    if (s_do_sys && s_kind != KIND_2HD) {
        fputs("Parameters not supported by drive\n", stdout);
        return 4;
    }
    dsk_fs_quiet = 1;
    if (s_do_sys) {
        rc = collect_sys();
        if (rc) return rc;
    }
    ok = 0;
    for (;;) {
        ok = format_pass() == 0;
        if (s_backup) break;
        printf("Format another (Y/N)?");
        fflush(stdout);
        do {
            key = get_key();
        } while (key != 'Y' && key != 'y' && key != 'N' && key != 'n');
        putchar(key);
        printf("\n");
        if (key == 'N' || key == 'n') break;
    }
    return ok ? 0 : 4;
}
