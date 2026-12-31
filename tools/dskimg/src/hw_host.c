/* hw_host.c: a file as a disk; on Windows also a floppy drive (A: ...) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#ifdef _WIN32
#include <windows.h>
#include <winioctl.h>
#endif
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
    int  used;
    FILE *fp;
    Geo   g;
#ifdef _WIN32
    HANDLE h;
    int  ro;
    int  locked;
    int  ready;
    int  uspt;
    int  mtype;
    int  dead;
#endif
} Slot;

static Slot  h_slot[2];
static Slot *h_cur = &h_slot[0];
static int   h_bc = -1, h_bh = -1, h_br = -1;

void hw_set_da(int da) { (void)da; }

#ifdef _WIN32
enum { MT_UNKNOWN = 0, MT_F5_1PT2 = 1, MT_REMOVABLE = 11, MT_FIXED = 12, TYPES_MAX = 32, BOUNCE_MAX = 16384, ST_FAIL = 0xFF };

static char     h_sel[260];
static uint8_t *h_bounce;

static int win_err(void)
{
    int e = (int)(GetLastError() & 0xFF);
    return e ? e : ST_FAIL;
}

static HANDLE win_handle(char const* drv, DWORD acc)
{
    char path[8];
    sprintf(path, "\\\\.\\%c:", drv[0]);
    return CreateFileA(path, acc, FILE_SHARE_READ | FILE_SHARE_WRITE, 0, OPEN_EXISTING, 0, 0);
}

static int win_types(HANDLE h, DISK_GEOMETRY *t)
{
    DWORD n = 0;
    if (!DeviceIoControl(h, IOCTL_DISK_GET_MEDIA_TYPES, 0, 0, t, TYPES_MAX * sizeof(*t), &n, 0)) return 0;
    return (int)(n / sizeof(*t));
}

static int win_floppy(HANDLE h, int *kind)
{
    DISK_GEOMETRY t[TYPES_MAX];
    int i, n = win_types(h, t), ok = 0;
    *kind = 2;
    for (i = 0; i < n; ++i) {
        int m = (int)t[i].MediaType;
        if (m != MT_UNKNOWN && m != MT_REMOVABLE && m != MT_FIXED) ok = 1;
        if (m == MT_F5_1PT2) *kind = 1;
    }
    return ok;
}

static int win_open(Slot *s, char const* drv)
{
    char root[4];
    DISK_GEOMETRY dg;
    DWORD n;
    int kind, ok;
    sprintf(root, "%c:\\", drv[0]);
    if (GetDriveTypeA(root) != DRIVE_REMOVABLE) {
        EPRINTF(stderr, "error: %s is not a removable drive\n", drv);
        return -1;
    }
    s->ro = 0;
    s->h = win_handle(drv, GENERIC_READ | GENERIC_WRITE);
    if (s->h == INVALID_HANDLE_VALUE) {
        s->ro = 1;
        s->h = win_handle(drv, GENERIC_READ);
    }
    if (s->h == INVALID_HANDLE_VALUE) {
        EPRINTF(stderr, "error: cannot open %s (Windows error %lu)\n", drv, (unsigned long)GetLastError());
        s->h = 0;
        return -1;
    }
    ok = win_floppy(s->h, &kind);
    if (ok && DeviceIoControl(s->h, IOCTL_DISK_GET_DRIVE_GEOMETRY, 0, 0, &dg, sizeof(dg), &n, 0))
        ok = (double)dg.Cylinders.QuadPart * dg.TracksPerCylinder * dg.SectorsPerTrack * dg.BytesPerSector <= 3000000.0;
    else if (ok && GetLastError() == ERROR_NOT_READY)
        ok = -1;
    if (ok <= 0) {
        if (ok) EPRINTF(stderr, "error: no disk in %s\n", drv);
        else    EPRINTF(stderr, "error: %s is not a floppy disk drive\n", drv);
        CloseHandle(s->h);
        s->h = 0;
        return -1;
    }
    DeviceIoControl(s->h, FSCTL_ALLOW_EXTENDED_DASD_IO, 0, 0, 0, 0, &n, 0);
    s->locked = 0;
    s->ready = 0;
    s->mtype = -1;
    return 0;
}

static void win_close(Slot *s)
{
    DWORD n;
    if (s->locked) DeviceIoControl(s->h, FSCTL_UNLOCK_VOLUME, 0, 0, 0, 0, &n, 0);
    CloseHandle(s->h);
    s->h = 0;
}

static int win_lock(Slot *s)
{
    DWORD n;
    int i;
    if (s->locked) return 0;
    if (s->ro) { hw_status = ERROR_WRITE_PROTECT; return -1; }
    for (i = 0; i < 10; ++i) {
        if (DeviceIoControl(s->h, FSCTL_LOCK_VOLUME, 0, 0, 0, 0, &n, 0)) break;
        Sleep(200);
    }
    if (i == 10) {
        hw_status = win_err();
        EPRINTF(stderr, "error: cannot lock %s (a program is using it)\n", s->name);
        return -1;
    }
    DeviceIoControl(s->h, FSCTL_DISMOUNT_VOLUME, 0, 0, 0, 0, &n, 0);
    s->locked = 1;
    return 0;
}

static int win_ready(Slot *s)
{
    DISK_GEOMETRY dg;
    DWORD n;
    if (s->ready) return 0;
    if (s->dead) { hw_status = s->dead; return -1; }
    if (!DeviceIoControl(s->h, IOCTL_DISK_GET_DRIVE_GEOMETRY, 0, 0, &dg, sizeof(dg), &n, 0)) {
        hw_status = s->dead = win_err();
        return -1;
    }
    if ((int)dg.BytesPerSector != s->g.ss || (int)dg.Cylinders.LowPart != s->g.cyl || (int)dg.TracksPerCylinder != s->g.heads ||
        ((int)dg.SectorsPerTrack != s->g.spt && !(dg.SectorsPerTrack == 9 && s->g.spt == 8))) {
        hw_status = s->dead = ST_FAIL;
        EPRINTF(stderr, "the disk in %s is %d x %d x %d x %d bytes\n", s->name, (int)dg.Cylinders.LowPart,
                (int)dg.TracksPerCylinder, (int)dg.SectorsPerTrack, (int)dg.BytesPerSector);
        return -1;
    }
    s->uspt = (int)dg.SectorsPerTrack;
    s->ready = 1;
    return 0;
}

static int win_reopen(Slot *s)
{
    HANDLE h;
    int locked = s->locked;
    win_close(s);
    s->locked = 0;
    s->ready = 0;
    h = win_handle(s->name, s->ro ? GENERIC_READ : GENERIC_READ | GENERIC_WRITE);
    s->h = h;
    if (h == INVALID_HANDLE_VALUE) { hw_status = s->dead = win_err(); return -1; }
    if (locked && win_lock(s)) return -1;
    return win_ready(s);
}

static int win_xfer(Slot *s, int wr, long pos, DWORD len)
{
    DWORD n = 0;
    BOOL ok;
    if (SetFilePointer(s->h, pos, 0, FILE_BEGIN) == INVALID_SET_FILE_POINTER) { hw_status = win_err(); return -1; }
    ok = wr ? WriteFile(s->h, h_bounce, len, &n, 0) : ReadFile(s->h, h_bounce, len, &n, 0);
    if (!ok || n != len) { hw_status = ok ? ST_FAIL : win_err(); return -1; }
    return 0;
}

static int win_io(Slot *s, int wr, int c, int h, int r, int ss, int nsec, void *buf)
{
    DWORD len = (DWORD)ss * (DWORD)nsec;
    long pos;
    if (ss != s->g.ss || len > BOUNCE_MAX || win_ready(s)) return 1;
    if (wr && win_lock(s)) return 1;
    if (!h_bounce) h_bounce = (uint8_t *)VirtualAlloc(0, BOUNCE_MAX, MEM_COMMIT, PAGE_READWRITE);
    if (!h_bounce) { hw_status = ST_FAIL; return 1; }
    pos = ((long)(c * s->g.heads + h) * s->uspt + (r - 1)) * (long)ss;
    if (wr) memcpy(h_bounce, buf, len);
    if (win_xfer(s, wr, pos, len)) {
        if (hw_status != ERROR_INVALID_PARAMETER || win_reopen(s) || win_xfer(s, wr, pos, len)) return 1;
    }
    if (!wr) memcpy(buf, h_bounce, len);
    hw_status = 0;
    return 0;
}

static int win_format(Slot *s, int c, int h, int nsec, int ss)
{
    DISK_GEOMETRY t[TYPES_MAX];
    FORMAT_PARAMETERS fp;
    DWORD n;
    int i, k;
    hw_status = ST_FAIL;
    if (s->mtype == -1) {
        s->mtype = -2;
        k = win_types(s->h, t);
        for (i = 0; i < k; ++i)
            if ((int)t[i].Cylinders.LowPart == s->g.cyl && (int)t[i].TracksPerCylinder == s->g.heads &&
                (int)t[i].SectorsPerTrack == nsec && (int)t[i].BytesPerSector == ss)
                s->mtype = (int)t[i].MediaType;
        if (s->mtype < 0)
            EPRINTF(stderr, "error: %s does not format %d x %d x %d x %d bytes\n", s->name, s->g.cyl, s->g.heads, nsec, ss);
    }
    if (s->mtype < 0 || win_lock(s)) return 1;
    memset(&fp, 0, sizeof(fp));
    fp.MediaType = (MEDIA_TYPE)s->mtype;
    fp.StartCylinderNumber = (DWORD)c;
    fp.EndCylinderNumber = (DWORD)c;
    fp.StartHeadNumber = (DWORD)h;
    fp.EndHeadNumber = (DWORD)h;
    if (!DeviceIoControl(s->h, IOCTL_DISK_FORMAT_TRACKS, &fp, sizeof(fp), 0, 0, &n, 0)) { hw_status = win_err(); return 1; }
    s->ready = 0;
    s->dead = 0;
    hw_status = 0;
    return 0;
}

static int win_probe(Slot *s, Geo *g)
{
    DISK_GEOMETRY dg;
    DWORD n;
    if (!DeviceIoControl(s->h, IOCTL_DISK_GET_DRIVE_GEOMETRY, 0, 0, &dg, sizeof(dg), &n, 0)) { hw_status = win_err(); return -1; }
    g->cyl = (int)dg.Cylinders.LowPart;
    g->heads = (int)dg.TracksPerCylinder;
    g->spt = (int)dg.SectorsPerTrack;
    g->ss = (int)dg.BytesPerSector;
    g->b0 = 0;
    return geo_check(g);
}

static int win_wprot(Slot *s)
{
    DWORD n;
    return !DeviceIoControl(s->h, IOCTL_DISK_IS_WRITABLE, 0, 0, 0, 0, &n, 0) && GetLastError() == ERROR_WRITE_PROTECT;
}

static int win_kind(char const* drv)
{
    HANDLE h = win_handle(drv, 0);
    int kind = 0;
    if (h == INVALID_HANDLE_VALUE) return 0;
    if (!win_floppy(h, &kind)) kind = 0;
    CloseHandle(h);
    return kind;
}
#define IS_DRV(s) ((s)->h != 0)
#else
#define IS_DRV(s) 0
#endif

int hw_open(char const* drv, Geo const* want)
{
    char const* bad = getenv("DSKIMG_HOSTBAD");
    int i;
    Slot *s = 0;
    if (bad) sscanf(bad, "%d,%d,%d", &h_bc, &h_bh, &h_br);
    for (i = 0; i < 2; ++i)
        if (h_slot[i].used && !strcmp(h_slot[i].name, drv)) s = &h_slot[i];
    if (!s) {
        for (i = 0; i < 2 && h_slot[i].used; ++i) ;
        if (i == 2) return -1;
        s = &h_slot[i];
        memset(s, 0, sizeof(*s));
        strncpy(s->name, drv, sizeof(s->name) - 1);
#ifdef _WIN32
        if (is_drive(drv)) {
            if (win_open(s, drv)) return -1;
        } else
#endif
        {
            s->fp = fopen(drv, "rb+");
            if (!s->fp) s->fp = fopen(drv, "wb+");
            if (!s->fp) return -1;
        }
        s->used = 1;
    }
    if (want) {
        s->g = *want;
#ifdef _WIN32
        if (IS_DRV(s)) {
            s->ready = 0;
            s->dead = 0;
            s->mtype = -1;
            if (want->b0 || (want->ss != 512 && want->ss != 1024)) {
                EPRINTF(stderr, "error: a Windows drive handles only 512 and 1024 byte sectors, without the FM boot track\n");
                win_close(s);
                s->used = 0;
                return -1;
            }
        }
#endif
    }
    h_cur = s;
    return 0;
}

int hw_select(char const* drv)
{
    int i;
    for (i = 0; i < 2; ++i)
        if (h_slot[i].used && !strcmp(h_slot[i].name, drv)) { h_cur = &h_slot[i]; return 0; }
#ifdef _WIN32
    strncpy(h_sel, drv, sizeof(h_sel) - 1);
#endif
    return -1;
}

void hw_close(void)
{
    int i;
    for (i = 0; i < 2; ++i) {
        Slot *s = &h_slot[i];
        if (!s->used) continue;
#ifdef _WIN32
        if (IS_DRV(s)) win_close(s);
#endif
        if (s->fp) fclose(s->fp);
        s->fp = 0;
        s->used = 0;
    }
}

int hw_probe(Geo *g)
{
    long sz;
#ifdef _WIN32
    if (IS_DRV(h_cur)) {
        if (win_probe(h_cur, g)) return -1;
        h_cur->ready = 0;
    } else
#endif
    {
        fseek(h_cur->fp, 0L, SEEK_END);
        sz = ftell(h_cur->fp);
        if (geo_by_size((uint32_t)sz, g)) return -1;
    }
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
#ifdef _WIN32
    if (IS_DRV(h_cur)) return win_io(h_cur, 0, c, h, r, ss, 1, buf);
#endif
    if (c == h_bc && h == h_bh && r == h_br) return 1;
    fseek(h_cur->fp, off(c, h, r, ss), SEEK_SET);
    return fread(buf, 1, ss, h_cur->fp) == (size_t)ss ? 0 : 1;
}

int hw_write(int c, int h, int r, int ss, void const* buf)
{
#ifdef _WIN32
    if (IS_DRV(h_cur)) return win_io(h_cur, 1, c, h, r, ss, 1, (void *)buf);
#endif
    fseek(h_cur->fp, off(c, h, r, ss), SEEK_SET);
    return fwrite(buf, 1, ss, h_cur->fp) == (size_t)ss ? 0 : 1;
}

int hw_read_trk(int c, int h, int first, int nsec, int ss, void *buf)
{
#ifdef _WIN32
    if (IS_DRV(h_cur)) return win_io(h_cur, 0, c, h, first, ss, nsec, buf);
#endif
    (void)c; (void)h; (void)first; (void)nsec; (void)ss; (void)buf;
    return -1;
}

int hw_write_trk(int c, int h, int first, int nsec, int ss, void const* buf)
{
#ifdef _WIN32
    if (IS_DRV(h_cur)) return win_io(h_cur, 1, c, h, first, ss, nsec, (void *)buf);
#endif
    (void)c; (void)h; (void)first; (void)nsec; (void)ss; (void)buf;
    return -1;
}

int hw_format(int c, int h, int nsec, uint8_t const* ids, int ss)
{
#ifdef _WIN32
    if (IS_DRV(h_cur)) return win_format(h_cur, c, h, nsec, ss);
#endif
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
#ifdef _WIN32
    if (IS_DRV(h_cur)) return win_wprot(h_cur);
#endif
    return wp && !strcmp(wp, h_cur->name);
}

int hw_default_boot(Geo const* g)
{
    (void)g;
    return 0;
}

int hw_probe_boot(Geo const* g)
{
#ifdef _WIN32
    if (IS_DRV(h_cur)) return 0;
#endif
    fseek(h_cur->fp, 0L, SEEK_END);
    return geo_boot_by_size(g, (uint32_t)ftell(h_cur->fp));
}

int hw_drive_kind(void)
{
#ifdef _WIN32
    if (h_cur->used && IS_DRV(h_cur)) return win_kind(h_cur->name);
    if (!h_cur->used && is_drive(h_sel)) return win_kind(h_sel);
#endif
    return 0;
}
