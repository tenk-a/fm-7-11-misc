/* hw_linux.c: Linux drives - /dev/fd0 (FDRAWCMD, or FDDEFPRM + block I/O), */
/* a USB floppy drive (SG_IO) and a plain file */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <errno.h>
#include <signal.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <linux/fd.h>
#include <scsi/sg.h>
#include "dsk.h"

enum { K_NONE, K_FILE, K_FDC, K_PRM, K_USB };
enum { BOUNCE_MAX = 12288, ST_FAIL = 0xFF, ST_NW = 0x02, ST_DE = 0x20 };

typedef struct Slot {
    char name[260];
    int  kind;
    int  fd;
    int  iofd;
    int  unit;
    int  cmos;
    int  rate;
    int  dstep;
    int  ready;
    int  fmt;
    int  ro;
    int  wp;
    int  wrote;
    int  uspt;
    Geo  g;
} Slot;

int hw_status;

static Slot     s_slot[2];
static Slot    *s_cur = &s_slot[0];
static int      s_dstep;
static int      s_sig;
static char     s_sel[260];
static uint8_t *s_bounce;

void hw_set_da(int da) { (void)da; }
void hw_set_dstep(int on) { s_dstep = on; }
int  hw_write_ok(Geo const* g) { (void)g; return 1; }
int  hw_default_boot(Geo const* g) { (void)g; return 0; }
int  hw_fmt_prep(void) { return 0; }

static void gaps(int ss, int nsec, int *rw, int *fmt)
{
    switch (ss) {
    case 128:
        *rw = 0x07; *fmt = 0x1B;
        break;
    case 256:
        if (nsec > 16) { *rw = 0x0E; *fmt = 0x36; } else { *rw = 0x20; *fmt = 0x32; }
        break;
    case 1024:
        *rw = 0x35; *fmt = 0x74;
        break;
    default:
        if (nsec >= 18) { *rw = 0x1B; *fmt = 0x6C; }
        else if (nsec >= 15) { *rw = 0x1B; *fmt = 0x54; }
        else { *rw = 0x2A; *fmt = 0x50; }
        break;
    }
}

static int rate_for(Slot const* s, Geo const* g)
{
    if (g->spt * g->ss >= 6000) return 0;
    return s->cmos == 2 ? 1 : 2;
}

static int trk_spt(Slot const* s, int ss)
{
    if (ss == 128) return BOOT_SPT;
    return s->g.spt ? s->g.spt : 9;
}

static int fdc_raw(Slot *s, unsigned flags, int c, uint8_t const* cmd, int ncmd, void *data, long len, uint8_t *reply)
{
    struct floppy_raw_cmd rc;
    memset(&rc, 0, sizeof(rc));
    rc.flags = flags | FD_RAW_INTR | FD_RAW_NEED_SEEK | FD_RAW_SPIN;
    rc.track = s->dstep ? c * 2 : c;
    rc.rate = (unsigned char)s->rate;
    rc.cmd_count = (unsigned char)ncmd;
    memcpy(rc.cmd, cmd, (size_t)ncmd);
    rc.data = data;
    rc.length = len;
    if (ioctl(s->fd, FDRAWCMD, &rc) < 0) { hw_status = ST_FAIL; return -1; }
    if (rc.reply_count < 2 || (rc.reply[0] & 0xC0) || (rc.flags & FD_RAW_HARDFAILURE)) {
        hw_status = rc.reply_count < 2 ? ST_FAIL : rc.reply[1] ? rc.reply[1] : rc.reply[0];
        return 1;
    }
    if (reply) memcpy(reply, rc.reply, 7);
    hw_status = 0;
    return 0;
}

static int fdc_rw(Slot *s, int wr, int c, int h, int r, int ss, int nsec, void *buf)
{
    uint8_t cmd[9];
    int rg, fg;
    gaps(ss, trk_spt(s, ss), &rg, &fg);
    cmd[0] = (uint8_t)((wr ? 0x05 : 0x06) | (ss == 128 ? 0 : 0x40));
    cmd[1] = (uint8_t)((h << 2) | s->unit);
    cmd[2] = (uint8_t)c;
    cmd[3] = (uint8_t)h;
    cmd[4] = (uint8_t)r;
    cmd[5] = (uint8_t)ss_to_n(ss);
    cmd[6] = (uint8_t)(r + nsec - 1);
    cmd[7] = (uint8_t)rg;
    cmd[8] = (uint8_t)(ss == 128 ? 0x80 : 0xFF);
    if (wr) s->wrote = 1;
    return fdc_raw(s, wr ? FD_RAW_WRITE : FD_RAW_READ, c, cmd, 9, buf, (long)ss * nsec, 0);
}

static int fdc_readid(Slot *s, int c, int h, uint8_t *id)
{
    uint8_t cmd[2], rp[7];
    cmd[0] = 0x4A;
    cmd[1] = (uint8_t)((h << 2) | s->unit);
    if (fdc_raw(s, 0, c, cmd, 2, 0, 0, rp)) return -1;
    memcpy(id, rp + 3, 4);
    return 0;
}

static int fdc_format(Slot *s, int c, int h, int nsec, uint8_t const* ids, int ss)
{
    uint8_t cmd[6], idb[SPT_MAX * 4];
    int rg, fg;
    gaps(ss, nsec, &rg, &fg);
    memcpy(idb, ids, (size_t)nsec * 4);
    cmd[0] = (uint8_t)(ss == 128 ? 0x0D : 0x4D);
    cmd[1] = (uint8_t)((h << 2) | s->unit);
    cmd[2] = (uint8_t)ss_to_n(ss);
    cmd[3] = (uint8_t)nsec;
    cmd[4] = (uint8_t)fg;
    cmd[5] = 0xE5;
    s->wrote = 1;
    return fdc_raw(s, FD_RAW_WRITE, c, cmd, 6, idb, (long)nsec * 4, 0);
}

static int fdc_has_raw(Slot *s)
{
    struct floppy_raw_cmd rc;
    memset(&rc, 0, sizeof(rc));
    rc.flags = FD_RAW_NO_MOTOR;
    rc.cmd_count = 2;
    rc.cmd[0] = 0x04;
    rc.cmd[1] = (unsigned char)s->unit;
    return ioctl(s->fd, FDRAWCMD, &rc) == 0 || errno == EIO;
}

static int fdc_wprot(Slot *s)
{
    uint8_t* b = dsk_trkbuf(1024);
    int ss = s->g.b0 ? s->g.b0 : s->g.ss;
    int wp = 0;
    if (!b) return 0;
    if (ss && fdc_rw(s, 0, 0, 0, 1, ss, 1, b) == 0)
        wp = fdc_rw(s, 1, 0, 0, 1, ss, 1, b) == 1 && (hw_status & ST_NW);
    dsk_trkfree(b);
    return wp;
}

static int fdc_probe(Slot *s, Geo *g)
{
    static uint8_t const rates[3] = {0, 2, 1};
    static int const spts[3][4] = {{26, 16, 0, 0}, {18, 15, 9, 8}, {8, 5, 0, 0}};
    uint8_t id[4];
    uint8_t* b = dsk_trkbuf(1024);
    int i, k, n, rc = -1;
    if (!b) return -1;
    s->dstep = 0;
    for (i = 0; i < 3; ++i) {
        s->rate = rates[i];
        if (fdc_readid(s, 0, 1, id) == 0) break;
    }
    n = i < 3 ? id[3] : 0;
    if (n >= 1 && n <= 3) {
        g->heads = 2; g->ss = 128 << n; g->b0 = 0; g->spt = 0;
        for (k = 0; k < 4 && spts[n - 1][k] && !g->spt; ++k)
            if (fdc_rw(s, 0, 0, 1, spts[n - 1][k], g->ss, 1, b) == 0) g->spt = spts[n - 1][k];
    }
    if (n >= 1 && n <= 3 && g->spt) {
        if (s->rate == 0) g->cyl = g->ss == 512 ? 80 : 77;
        else if (s->cmos == 1) g->cyl = 40;
        else if (fdc_readid(s, 2, 1, id) == 0 && id[0] == 1) { g->cyl = 40; s->dstep = 1; }
        else g->cyl = 80;
        if (fdc_rw(s, 0, 0, 0, 1, 128, 1, b) == 0 && fdc_rw(s, 0, 0, 0, BOOT_SPT, 128, 1, b) == 0) g->b0 = 128;
        rc = 0;
    }
    dsk_trkfree(b);
    return rc;
}

static int prm_set(Slot *s)
{
    struct floppy_struct fs;
    Geo const* g = &s->g;
    int n = ss_to_n(g->ss), rg, fg;
    long units = (long)g->spt * g->ss;
    if (n < 1 || !units || units % 512) return -1;
    gaps(g->ss, g->spt, &rg, &fg);
    memset(&fs, 0, sizeof(fs));
    fs.sect = (unsigned)(units / 512);
    fs.head = (unsigned)g->heads;
    fs.track = (unsigned)g->cyl;
    fs.size = fs.sect * fs.head * fs.track;
    fs.stretch = s->dstep ? 1 : 0;
    fs.gap = (unsigned char)rg;
    fs.rate = (unsigned char)(s->rate | (((n + 6) & 7) << 3));
    fs.spec1 = (unsigned char)(s->rate ? 0xDF : 0xCF);
    fs.fmt_gap = (unsigned char)fg;
    return ioctl(s->fd, FDDEFPRM, &fs) ? -1 : 0;
}

static int prm_ready(Slot *s)
{
    void *p;
    if (s->fmt) { ioctl(s->fd, FDFMTEND); s->fmt = 0; }
    if (!s->ready) {
        if (s->iofd >= 0) { close(s->iofd); s->iofd = -1; }
        if (prm_set(s)) return -1;
        s->ready = 1;
    }
    if (s->iofd < 0) {
        s->ro = 0; s->wp = 0;
        s->iofd = open(s->name, O_RDWR | O_DIRECT);
        if (s->iofd < 0 && errno == EINVAL) s->iofd = open(s->name, O_RDWR | O_SYNC);
        if (s->iofd < 0) {
            s->ro = 1;
            s->wp = errno == EROFS;
            s->iofd = open(s->name, O_RDONLY | O_DIRECT);
            if (s->iofd < 0) s->iofd = open(s->name, O_RDONLY);
        }
        if (s->iofd < 0) return -1;
    }
    if (!s_bounce) {
        if (posix_memalign(&p, 4096, BOUNCE_MAX)) return -1;
        s_bounce = (uint8_t *)p;
    }
    return 0;
}

static int prm_io(Slot *s, int wr, int c, int h, int r, int ss, int nsec, void *buf)
{
    size_t len = (size_t)ss * nsec, alen;
    off_t o, a;
    hw_status = ST_FAIL;
    if (ss != s->g.ss || prm_ready(s)) return 1;
    if (wr && s->ro) { hw_status = ST_NW; return 1; }
    o = ((off_t)(c * s->g.heads + h) * s->g.spt + (r - 1)) * ss;
    a = o & ~(off_t)511;
    alen = (size_t)(((o + (off_t)len + 511) & ~(off_t)511) - a);
    if (alen > BOUNCE_MAX) return 1;
    hw_status = ST_DE;
    if (!wr || alen != len) {
        if (pread(s->iofd, s_bounce, alen, a) != (ssize_t)alen) {
            if (!wr) return 1;
            memset(s_bounce, 0, alen);
        }
    }
    if (!wr) {
        memcpy(buf, s_bounce + (o - a), len);
        hw_status = 0;
        return 0;
    }
    memcpy(s_bounce + (o - a), buf, len);
    s->wrote = 1;
    if (pwrite(s->iofd, s_bounce, alen, a) != (ssize_t)alen) {
        if (errno == EROFS) hw_status = ST_NW;
        return 1;
    }
    hw_status = 0;
    return 0;
}

static int prm_format(Slot *s, int c, int h, int nsec, int ss)
{
    struct format_descr fd;
    hw_status = ST_FAIL;
    if (ss != s->g.ss || nsec != s->g.spt) return 1;
    if (s->iofd >= 0) { close(s->iofd); s->iofd = -1; }
    if (!s->ready) {
        if (prm_set(s)) return 1;
        s->ready = 1;
    }
    if (!s->fmt) {
        if (ioctl(s->fd, FDFMTBEG)) return 1;
        s->fmt = 1;
    }
    memset(&fd, 0, sizeof(fd));
    fd.head = (unsigned)h;
    fd.track = (unsigned)c;
    s->wrote = 1;
    if (ioctl(s->fd, FDFMTTRK, &fd)) {
        if (errno == EROFS) hw_status = ST_NW;
        return 1;
    }
    hw_status = 0;
    return 0;
}

static int prm_probe(Slot *s, Geo *g)
{
    static char const* const cand[] = {"", "1440", "1200", "2hd1024", "2hd256", "720", "2dd256", "360", "2d256", 0};
    uint8_t* b = dsk_trkbuf(1024);
    Geo hint = *g;
    int i, rc = -1;
    if (!b) return -1;
    for (i = 0; rc && cand[i]; ++i) {
        if (i == 0) {
            if (geo_check(&hint)) continue;
            *g = hint;
        } else
            geo_preset(cand[i], g);
        g->heads = 2; g->b0 = 0;
        s->g = *g;
        s->rate = rate_for(s, g);
        s->dstep = s_dstep || (g->cyl <= 42 && s->cmos > 1);
        s->ready = 0;
        if (prm_io(s, 0, 0, 1, 1, g->ss, 1, b) == 0 &&
            prm_io(s, 0, 0, 1, g->spt, g->ss, 1, b) == 0 &&
            prm_io(s, 0, g->cyl - 1, 1, g->spt, g->ss, 1, b) == 0)
            rc = 0;
    }
    if (!rc && g->cyl == 77 && prm_io(s, 0, 0, 0, 1, g->ss, 1, b)) g->b0 = 128;
    dsk_trkfree(b);
    return rc;
}

static int sg_cmd(Slot *s, uint8_t const* cdb, int ncdb, int dir, void *buf, unsigned len, unsigned ms)
{
    struct sg_io_hdr io;
    uint8_t sense[32];
    int rt, key = 0;
    for (rt = 0; rt < 3; ++rt) {
        memset(&io, 0, sizeof(io));
        memset(sense, 0, sizeof(sense));
        io.interface_id = 'S';
        io.cmdp = (unsigned char *)cdb;
        io.cmd_len = (unsigned char)ncdb;
        io.dxfer_direction = dir;
        io.dxferp = buf;
        io.dxfer_len = len;
        io.sbp = sense;
        io.mx_sb_len = (unsigned char)sizeof(sense);
        io.timeout = ms;
        if (ioctl(s->fd, SG_IO, &io) < 0) { hw_status = ST_FAIL; return -1; }
        if (!io.status && !io.host_status && !io.driver_status) { hw_status = 0; return 0; }
        key = sense[2] & 0x0F;
        if (key != 6) break;
    }
    hw_status = key ? key : ST_FAIL;
    return 1;
}

static int usb_capacity(Slot *s, uint32_t *blocks, uint32_t *blen)
{
    static uint8_t const cdb[10] = {0x25, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    uint8_t d[8];
    if (sg_cmd(s, cdb, 10, SG_DXFER_FROM_DEV, d, 8, 20000)) return -1;
    *blocks = (((uint32_t)d[0] << 24) | ((uint32_t)d[1] << 16) | ((uint32_t)d[2] << 8) | d[3]) + 1;
    *blen = ((uint32_t)d[4] << 24) | ((uint32_t)d[5] << 16) | ((uint32_t)d[6] << 8) | d[7];
    return 0;
}

static int usb_check(Slot *s)
{
    static uint8_t const cdb[6] = {0x12, 0, 0, 0, 36, 0};
    uint8_t d[36];
    uint32_t blocks, blen;
    memset(d, 0, sizeof(d));
    if (sg_cmd(s, cdb, 6, SG_DXFER_FROM_DEV, d, 36, 20000)) {
        EPRINTF(stderr, "error: %s does not answer SCSI commands (not a USB floppy drive?)\n", s->name);
        return -1;
    }
    if ((d[0] & 0x1F) != 0 || !(d[1] & 0x80)) {
        EPRINTF(stderr, "error: %s is not a removable disk drive\n", s->name);
        return -1;
    }
    if (usb_capacity(s, &blocks, &blen) == 0 && blocks > 5760) {
        EPRINTF(stderr, "error: %s is not a floppy disk (%lu blocks)\n", s->name, (unsigned long)blocks);
        return -1;
    }
    return 0;
}

static int usb_geo(Slot *s, Geo const* g)
{
    s->uspt = 0;
    if (g->heads == 2 && !g->b0) {
        if (g->ss == 1024 && g->cyl == 77 && g->spt == 8) s->uspt = 8;
        else if (g->ss == 512 && g->cyl == 80 && (g->spt == 18 || g->spt == 15)) s->uspt = g->spt;
        else if (g->ss == 512 && g->cyl == 80 && (g->spt == 9 || g->spt == 8)) s->uspt = 9;
    }
    return s->uspt ? 0 : -1;
}

static int usb_ready(Slot *s)
{
    uint32_t blocks, blen;
    if (!s->uspt) return -1;
    if (!s->ready) {
        if (usb_capacity(s, &blocks, &blen)) return -1;
        if (blocks != (uint32_t)s->g.cyl * 2 * s->uspt || blen != (uint32_t)s->g.ss) { hw_status = ST_FAIL; return -1; }
        s->ready = 1;
    }
    return 0;
}

static int usb_rw(Slot *s, int wr, int c, int h, int r, int ss, int nsec, void *buf)
{
    uint8_t cdb[10];
    uint32_t lba;
    if (ss != s->g.ss || usb_ready(s)) return 1;
    lba = (uint32_t)(c * 2 + h) * s->uspt + (r - 1);
    memset(cdb, 0, sizeof(cdb));
    cdb[0] = (uint8_t)(wr ? 0x2A : 0x28);
    cdb[2] = (uint8_t)(lba >> 24); cdb[3] = (uint8_t)(lba >> 16);
    cdb[4] = (uint8_t)(lba >> 8);  cdb[5] = (uint8_t)lba;
    cdb[8] = (uint8_t)nsec;
    return sg_cmd(s, cdb, 10, wr ? SG_DXFER_TO_DEV : SG_DXFER_FROM_DEV, buf, (unsigned)(ss * nsec), 30000);
}

static int usb_format(Slot *s, int c, int h, int nsec, int ss)
{
    uint8_t cdb[12], pl[12];
    uint32_t blocks = (uint32_t)s->g.cyl * 2 * nsec;
    if (!s->uspt || nsec != s->uspt || ss != s->g.ss) { hw_status = ST_FAIL; return 1; }
    memset(cdb, 0, sizeof(cdb));
    memset(pl, 0, sizeof(pl));
    cdb[0] = 0x04; cdb[1] = 0x17; cdb[2] = (uint8_t)c; cdb[8] = 12;
    pl[1] = (uint8_t)(0xB0 | h); pl[3] = 8;
    pl[4] = (uint8_t)(blocks >> 24); pl[5] = (uint8_t)(blocks >> 16);
    pl[6] = (uint8_t)(blocks >> 8);  pl[7] = (uint8_t)blocks;
    pl[9] = (uint8_t)(ss >> 16); pl[10] = (uint8_t)(ss >> 8); pl[11] = (uint8_t)ss;
    if (sg_cmd(s, cdb, 12, SG_DXFER_TO_DEV, pl, 12, 60000)) return 1;
    s->ready = 1;
    return 0;
}

static int usb_wprot(Slot *s)
{
    static uint8_t const cdb[10] = {0x5A, 0, 0x3F, 0, 0, 0, 0, 0, 8, 0};
    uint8_t d[8];
    memset(d, 0, sizeof(d));
    if (sg_cmd(s, cdb, 10, SG_DXFER_FROM_DEV, d, 8, 20000)) return 0;
    return (d[3] & 0x80) != 0;
}

static int usb_probe(Slot *s, Geo *g)
{
    uint32_t blocks, blen;
    if (usb_capacity(s, &blocks, &blen)) return -1;
    g->heads = 2; g->b0 = 0;
    if (blocks == 2880 && blen == 512) { g->cyl = 80; g->spt = 18; }
    else if (blocks == 2400 && blen == 512) { g->cyl = 80; g->spt = 15; }
    else if (blocks == 1440 && blen == 512) { g->cyl = 80; g->spt = 9; }
    else if (blocks == 1232 && blen == 1024) { g->cyl = 77; g->spt = 8; }
    else return -1;
    g->ss = (int)blen;
    return 0;
}

static off_t file_off(Slot const* s, int c, int h, int r, int ss)
{
    Geo const* g = &s->g;
    off_t t = (off_t)(c * g->heads + h);
    if (!g->b0) return (t * g->spt + (r - 1)) * ss;
    if (!t) return (off_t)(r - 1) * g->b0;
    return (off_t)geo_bspt(g) * g->b0 + ((t - 1) * g->spt + (r - 1)) * (off_t)ss;
}

static int file_rw(Slot *s, int wr, int c, int h, int r, int ss, void *buf)
{
    off_t o = file_off(s, c, h, r, ss);
    ssize_t k = wr ? pwrite(s->fd, buf, (size_t)ss, o) : pread(s->fd, buf, (size_t)ss, o);
    hw_status = k == (ssize_t)ss ? 0 : ST_FAIL;
    return hw_status != 0;
}

static void slot_close(Slot *s)
{
    if (s->kind == K_NONE) return;
    if (s->kind == K_PRM) {
        if (s->fmt) ioctl(s->fd, FDFMTEND);
        if (s->iofd >= 0) close(s->iofd);
        ioctl(s->fd, FDCLRPRM);
    }
    if ((s->kind == K_PRM || s->kind == K_FDC) && s->wrote) ioctl(s->fd, FDFLUSH);
    close(s->fd);
    s->kind = K_NONE;
}

static void on_signal(int sig)
{
    (void)sig;
    hw_close();
    _exit(1);
}

static void tell_kind(Slot const* s)
{
    static char told[2][260];
    char const* how = s->kind == K_FDC ? "FDC commands (FDRAWCMD)"
                    : s->kind == K_PRM ? "kernel geometry (no FDRAWCMD in this kernel)"
                    : "USB floppy drive (SCSI commands)";
    int i;
    for (i = 0; i < 2; ++i)
        if (!strcmp(told[i], s->name)) return;
    strcpy(told[told[0][0] ? 1 : 0], s->name);
    dsk_endline();
    printf("drive %s: %s\n", s->name, how);
    fflush(stdout);
}

static int open_fail(char const* drv)
{
    EPRINTF(stderr, "error: %s: %s\n", drv, strerror(errno));
    return -1;
}

static int open_dev(Slot *s, char const* drv)
{
    struct stat st;
    struct floppy_drive_params dp;
    memset(s, 0, sizeof(*s));
    strncpy(s->name, drv, sizeof(s->name) - 1);
    s->iofd = -1;
    if (stat(drv, &st) < 0) {
        if (errno != ENOENT || !strncmp(drv, "/dev/", 5)) return open_fail(drv);
        s->fd = open(drv, O_RDWR | O_CREAT, 0666);
        if (s->fd < 0) return open_fail(drv);
        s->kind = K_FILE;
        return 0;
    }
    if (S_ISREG(st.st_mode)) {
        s->fd = open(drv, O_RDWR);
        if (s->fd < 0) s->fd = open(drv, O_RDONLY);
        if (s->fd < 0) return open_fail(drv);
        s->kind = K_FILE;
        return 0;
    }
    if (!S_ISBLK(st.st_mode) && !S_ISCHR(st.st_mode)) {
        EPRINTF(stderr, "error: %s is not a drive or a file\n", drv);
        return -1;
    }
    s->fd = open(drv, O_RDWR | O_NDELAY);
    if (s->fd < 0 && S_ISBLK(st.st_mode) && major(st.st_rdev) == 2) s->fd = open(drv, 3 | O_NDELAY);
    if (s->fd < 0) s->fd = open(drv, O_RDONLY | O_NDELAY);
    if (s->fd < 0) return open_fail(drv);
    if (S_ISBLK(st.st_mode) && major(st.st_rdev) == 2) {
        s->unit = (int)(minor(st.st_rdev) & 3);
        if (ioctl(s->fd, FDGETDRVPRM, &dp) == 0) s->cmos = dp.cmos;
        s->kind = fdc_has_raw(s) ? K_FDC : K_PRM;
        if (!s_sig) {
            s_sig = 1;
            signal(SIGINT, on_signal);
            signal(SIGTERM, on_signal);
        }
        tell_kind(s);
        return 0;
    }
    s->kind = K_USB;
    if (usb_check(s)) {
        close(s->fd);
        s->kind = K_NONE;
        return -1;
    }
    tell_kind(s);
    return 0;
}

int hw_open(char const* drv, Geo const* want)
{
    Slot *s = 0;
    int i;
    for (i = 0; i < 2; ++i)
        if (s_slot[i].kind != K_NONE && !strcmp(s_slot[i].name, drv)) s = &s_slot[i];
    if (!s) {
        for (i = 0; i < 2 && s_slot[i].kind != K_NONE; ++i) ;
        if (i == 2) return -1;
        s = &s_slot[i];
        if (open_dev(s, drv)) return -1;
    }
    if (want) {
        s->g = *want;
        s->ready = 0;
        s->rate = rate_for(s, want);
        s->dstep = s_dstep || (want->cyl <= 42 && s->cmos > 1);
        if (s->kind == K_USB && usb_geo(s, want)) {
            EPRINTF(stderr, "error: a USB floppy drive handles only 80 x 2 x 18 / 15 / 9 x 512 and 77 x 2 x 8 x 1024\n");
            slot_close(s);
            return -1;
        }
    }
    s_cur = s;
    return 0;
}

int hw_select(char const* drv)
{
    int i;
    for (i = 0; i < 2; ++i)
        if (s_slot[i].kind != K_NONE && !strcmp(s_slot[i].name, drv)) { s_cur = &s_slot[i]; return 0; }
    strncpy(s_sel, drv, sizeof(s_sel) - 1);
    return -1;
}

void hw_close(void)
{
    slot_close(&s_slot[0]);
    slot_close(&s_slot[1]);
}

int hw_probe(Geo *g)
{
    Slot *s = s_cur;
    struct stat st;
    int rc = -1;
    switch (s->kind) {
    case K_FILE:
        if (fstat(s->fd, &st) == 0) rc = geo_by_size((uint32_t)st.st_size, g);
        break;
    case K_FDC:
        rc = fdc_probe(s, g);
        break;
    case K_PRM:
        rc = prm_probe(s, g);
        break;
    case K_USB:
        rc = usb_probe(s, g);
        break;
    default:
        break;
    }
    if (rc) return -1;
    dsk_probed_boot = 1;
    s->g = *g;
    s->ready = 0;
    if (s->kind == K_USB) usb_geo(s, g);
    return 0;
}

int hw_probe_boot(Geo const* g)
{
    Slot *s = s_cur;
    struct stat st;
    uint8_t* b;
    int n = 0;
    if (s->kind == K_FILE) return fstat(s->fd, &st) == 0 ? geo_boot_by_size(g, (uint32_t)st.st_size) : 0;
    if (s->kind != K_FDC || g->spt * g->ss < 6000) return 0;
    b = dsk_trkbuf(1024);
    if (!b) return 0;
    if (geo_probe_boot(g, b) == 128) n = 128;
    dsk_trkfree(b);
    return n;
}

static int rw(int wr, int c, int h, int r, int ss, int nsec, void *buf)
{
    Slot *s = s_cur;
    switch (s->kind) {
    case K_FILE:
        return nsec == 1 ? file_rw(s, wr, c, h, r, ss, buf) : -1;
    case K_FDC:
        return fdc_rw(s, wr, c, h, r, ss, nsec, buf);
    case K_PRM:
        return prm_io(s, wr, c, h, r, ss, nsec, buf);
    case K_USB:
        return usb_rw(s, wr, c, h, r, ss, nsec, buf);
    default:
        break;
    }
    hw_status = ST_FAIL;
    return -1;
}

int hw_read(int c, int h, int r, int ss, void *buf) { return rw(0, c, h, r, ss, 1, buf); }
int hw_write(int c, int h, int r, int ss, void const* buf) { return rw(1, c, h, r, ss, 1, (void *)buf); }
int hw_read_trk(int c, int h, int first, int nsec, int ss, void *buf) { return rw(0, c, h, first, ss, nsec, buf); }
int hw_write_trk(int c, int h, int first, int nsec, int ss, void const* buf) { return rw(1, c, h, first, ss, nsec, (void *)buf); }

int hw_format(int c, int h, int nsec, uint8_t const* ids, int ss)
{
    Slot *s = s_cur;
    switch (s->kind) {
    case K_FILE:
        return 0;
    case K_FDC:
        return fdc_format(s, c, h, nsec, ids, ss);
    case K_PRM:
        return prm_format(s, c, h, nsec, ss);
    case K_USB:
        return usb_format(s, c, h, nsec, ss);
    default:
        break;
    }
    hw_status = ST_FAIL;
    return -1;
}

int hw_wprot(void)
{
    Slot *s = s_cur;
    switch (s->kind) {
    case K_FDC:
        return fdc_wprot(s);
    case K_PRM:
        return prm_ready(s) == 0 && s->wp;
    case K_USB:
        return usb_wprot(s);
    default:
        break;
    }
    return 0;
}

int hw_drive_kind(void)
{
    struct stat st;
    struct floppy_drive_params dp;
    int fd, cmos = 0;
    if (s_cur->kind == K_USB) return 2;
    if (s_cur->kind == K_FDC || s_cur->kind == K_PRM) cmos = s_cur->cmos;
    else if (s_cur->kind == K_NONE && s_sel[0] && stat(s_sel, &st) == 0 && S_ISBLK(st.st_mode)) {
        if (major(st.st_rdev) != 2) return 2;
        fd = open(s_sel, O_RDONLY | O_NDELAY);
        if (fd >= 0) {
            if (ioctl(fd, FDGETDRVPRM, &dp) == 0) cmos = dp.cmos;
            close(fd);
        }
    }
    return cmos == 1 || cmos == 2 ? 1 : cmos > 2 ? 2 : 0;
}
