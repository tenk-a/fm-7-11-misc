/* mkfs.c: FAT12 file system writers (plain and FM-11 layout) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "dsk.h"

int      dsk_fs_quiet;
uint32_t dsk_fs_serial;

static void put16(uint8_t* b, int o, unsigned v)
{
    b[o] = (uint8_t)v;
    b[o + 1] = (uint8_t)(v >> 8);
}

static void put_serial(uint8_t* b)
{
    if (dsk_fs_serial) {
        b[0x27] = (uint8_t)dsk_fs_serial;
        b[0x28] = (uint8_t)(dsk_fs_serial >> 8);
        b[0x29] = (uint8_t)(dsk_fs_serial >> 16);
        b[0x2A] = (uint8_t)(dsk_fs_serial >> 24);
    } else {
        b[0x27] = 0x44; b[0x28] = 0x53; b[0x29] = 0x4B; b[0x2A] = 0x46;
    }
}

static int lba_write(Geo const* g, long lba, uint8_t const* buf)
{
    int per = g->heads * g->spt;
    int c = (int)(lba / per), r = (int)(lba % per);
    return hw_write(c, r / g->spt, r % g->spt + 1, g->ss, buf);
}

int fs_plain(Geo const* g)
{
    static uint8_t sb[1024];
    static uint8_t const code[] = {
        0xFA, 0x31, 0xC0, 0x8E, 0xD8, 0xBE, 0x5C, 0x7C, 0xAC, 0x08, 0xC0, 0x74, 0x09, 0xB4, 0x0E, 0xBB, 0x07, 0x00,
        0xCD, 0x10, 0xEB, 0xF2, 0xF4, 0xEB, 0xFD
    };
    long total = (long)g->cyl * g->heads * g->spt;
    long bytes = total * g->ss, clus, need;
    int ss = g->ss, spc = 1, rent, rsec, spf = 1, media, i, k;

    while (total / spc > 4084L) spc *= 2;
    rent = bytes <= 800000L ? 112 : (ss == 1024 ? 192 : 224);
    rsec = (rent * 32 + ss - 1) / ss;
    for (;; ++spf) {
        clus = (total - 1 - 2L * spf - rsec) / spc;
        need = ((clus + 2) * 3 + 1) / 2;
        if ((long)spf * ss >= need) break;
    }
    if (ss == 1024) media = 0xFE;
    else if (g->spt == 15) media = 0xF9;
    else if (g->spt == 18) media = 0xF0;
    else if (g->spt == 9) media = g->cyl >= 80 ? 0xF9 : 0xFD;
    else media = 0xFF;

    memset(sb, 0, sizeof(sb));
    sb[0] = 0xEB; sb[1] = 0x3C; sb[2] = 0x90;
    memcpy(sb + 3, "DSKFMT  ", 8);
    put16(sb, 0x0B, (unsigned)ss);
    sb[0x0D] = (uint8_t)spc;
    put16(sb, 0x0E, 1);
    sb[0x10] = 2;
    put16(sb, 0x11, (unsigned)rent);
    put16(sb, 0x13, (unsigned)total);
    sb[0x15] = (uint8_t)media;
    put16(sb, 0x16, (unsigned)spf);
    put16(sb, 0x18, (unsigned)g->spt);
    put16(sb, 0x1A, (unsigned)g->heads);
    sb[0x26] = 0x29;
    put_serial(sb);
    memcpy(sb + 0x2B, "NO NAME    ", 11);
    memcpy(sb + 0x36, "FAT12   ", 8);
    memcpy(sb + 0x3E, code, sizeof(code));
    memcpy(sb + 0x5C, "Not a system disk.\r\n", 20);
    sb[510] = 0x55; sb[511] = 0xAA;
    if (lba_write(g, 0, sb)) return -1;
    for (k = 0; k < 2; ++k)
        for (i = 0; i < spf; ++i) {
            memset(sb, 0, sizeof(sb));
            if (!i) { sb[0] = (uint8_t)media; sb[1] = 0xFF; sb[2] = 0xFF; }
            if (lba_write(g, 1L + (long)k * spf + i, sb)) return -1;
        }
    memset(sb, 0, sizeof(sb));
    for (i = 0; i < rsec; ++i)
        if (lba_write(g, 1L + 2L * spf + i, sb)) return -1;
    if (!dsk_fs_quiet)
        printf("file system: FAT12, media %02X, %ld x %d bytes, %d sect/cluster, %d root\n", media, total, ss, spc, rent);
    return 0;
}

static int   f_spf, f_spt, f_media;
static long  f_total;
static uint8_t const* s_boot;

static void fm_lsec(uint8_t* b, long k)
{
    memset(b, 0, 512);
    if (k == 0) {
        if (s_boot) {
            memcpy(b, s_boot, 512);
        } else {
            b[0] = 0xEB; b[1] = 0x3C; b[2] = 0x90;
            memcpy(b + 3, "FM11DOS ", 8);
            put16(b, 0x0B, 512);
            b[0x0D] = 2;
            put16(b, 0x0E, 1);
            b[0x10] = 2;
            put16(b, 0x11, 112);
            put16(b, 0x13, (unsigned)f_total);
            b[0x15] = (uint8_t)f_media;
            put16(b, 0x16, (unsigned)f_spf);
            put16(b, 0x18, (unsigned)f_spt);
            put16(b, 0x1A, 2);
            b[0x26] = 0x29;
            memcpy(b + 0x2B, "NO NAME    ", 11);
            memcpy(b + 0x36, "FAT12   ", 8);
            b[0x3E] = 0xFA; b[0x3F] = 0xF4; b[0x40] = 0xEB; b[0x41] = 0xFD;
            b[510] = 0x55; b[511] = 0xAA;
        }
        put_serial(b);
    } else if (k == 1 || k == 1 + f_spf) {
        b[0] = (uint8_t)f_media; b[1] = 0xFF; b[2] = 0xFF;
    }
}

static int fm_run(Geo const* g, int t, long k0, int n)
{
    static uint8_t pb[1024], lb[512];
    long o, bytes = (long)n * 512;
    int r = 1, j;
    for (o = 0; o < bytes; o += g->ss) {
        if (g->ss >= 512) {
            for (j = 0; j < g->ss / 512; ++j) fm_lsec(pb + j * 512, k0 + o / 512 + j);
        } else {
            fm_lsec(lb, k0 + o / 512);
            memcpy(pb, lb + (int)(o % 512), (size_t)g->ss);
        }
        if (hw_write(t / g->heads, t % g->heads, r, g->ss, pb)) return -1;
        if (++r > g->spt) { r = 1; ++t; }
    }
    return 0;
}

int fs_fm11(Geo const* g, uint8_t const* boot)
{
    static uint8_t lb[512];
    long clus;
    int i, tracks = g->cyl * g->heads;
    s_boot = boot;
    f_spt = (int)((long)g->spt * g->ss / 512);
    if (boot) {
        f_total = (long)(boot[0x13] | (boot[0x14] << 8));
        f_spf = boot[0x16] | (boot[0x17] << 8);
        f_media = boot[0x15];
    } else {
        if (g->b0) {
            f_total = 1 + (long)(tracks - 2) * f_spt;
            f_media = 0xF9;
        } else {
            f_total = (long)tracks * f_spt;
            f_media = 0xFD;
        }
        for (f_spf = 1;; ++f_spf) {
            clus = (f_total - 1 - 2L * f_spf - 7) / 2;
            if ((long)f_spf * 512 >= ((clus + 2) * 3 + 1) / 2) break;
        }
    }
    if (g->b0) {
        fm_lsec(lb, 0);
        for (i = 0; i < 4; ++i)
            if (hw_write(0, 0, i + 1, 128, lb + i * 128)) return -1;
        if (fm_run(g, 2, 1, 2 * f_spf + 7)) return -1;
    } else {
        if (fm_run(g, 0, 0, 1 + 2 * f_spf + 7)) return -1;
    }
    if (!dsk_fs_quiet)
        printf("file system: FAT12 (FM-11 layout), media %02X, %ld x 512 bytes, 2 sect/cluster\n", f_media, f_total);
    return 0;
}
