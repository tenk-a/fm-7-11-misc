/* fmsys.c: boot sector and BIOS shim of the FM-11 MS-DOS 2HD system disk */
#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include "dsk.h"

#define SHIM_CYL 76
#define FAT_SECS 2

static unsigned get16(uint8_t const* b, int o)
{
    return (unsigned)(b[o] | (b[o + 1] << 8));
}

static void put16(uint8_t* b, int o, unsigned v)
{
    b[o] = (uint8_t)v;
    b[o + 1] = (uint8_t)(v >> 8);
}

unsigned fat12_get(uint8_t const* fat, unsigned c)
{
    unsigned v = get16(fat, (int)(c * 3 / 2));
    return (c & 1) ? v >> 4 : v & 0xFFF;
}

void fat12_set(uint8_t* fat, unsigned c, unsigned val)
{
    int o = (int)(c * 3 / 2);
    unsigned v = get16(fat, o);
    if (c & 1)
        v = (v & 0x000F) | (val << 4);
    else
        v = (v & 0xF000) | (val & 0xFFF);
    put16(fat, o, v);
}

void fmsys_geo(Geo* g)
{
    memset(g, 0, sizeof(*g));
    g->cyl = 77;
    g->heads = 2;
    g->spt = 8;
    g->ss = 1024;
}

static int shim_rw(uint8_t* shim, int wr)
{
    int i;
    for (i = 0; i < FMSYS_SHIM / 1024; ++i) {
        uint8_t* p = shim + i * 1024;
        if (wr ? hw_write(SHIM_CYL, i / 8, i % 8 + 1, 1024, p) : hw_read(SHIM_CYL, i / 8, i % 8 + 1, 1024, p)) return -1;
    }
    return 0;
}

int fmsys_read(char const* drv, uint8_t* boot, uint8_t* shim)
{
    Geo g;
    int rc;
    fmsys_geo(&g);
    if (hw_open(drv, &g)) return -1;
    rc = hw_read(0, 0, 1, 1024, boot) || shim_rw(shim, 0);
    hw_close();
    if (rc || (boot[0] != 0xEB && boot[0] != 0xE9) || get16(boot, 0x0B) != 1024 || get16(boot, 0x13) != FMSYS_TOTAL
        || get16(boot, 512 + 0x0B) != 512 || get16(boot, 510) != 0xAA55)
        return -1;
    return 0;
}

int fmsys_write(uint8_t* boot, uint8_t* shim)
{
    if (shim_rw(shim, 1)) return -1;
    return hw_write(0, 0, 1, 1024, boot) ? -1 : 0;
}

void fmsys_bpb(uint8_t* boot, uint8_t const* bpb)
{
    uint8_t* b = boot + 512;
    memcpy(boot + 0x0B, bpb + 0x0B, 0x1C - 0x0B);
    memset(boot + 0x1C, 0, 0x26 - 0x1C);
    if (bpb[0x26] == 0x29) {
        memcpy(boot + 0x26, bpb + 0x26, 0x3E - 0x26);
    } else {
        boot[0x26] = 0x29;
        memset(boot + 0x27, 0, 4);
        memcpy(boot + 0x2B, "NO NAME    FAT12   ", 19);
    }
    put16(boot, 0x13, FMSYS_TOTAL);
    if (boot[0x15] < 0xF0) boot[0x15] = 0xFE;
    memcpy(b + 0x0B, boot + 0x0B, 0x3E - 0x0B);
    put16(b, 0x0B, 512);
    b[0x0D] = (uint8_t)(b[0x0D] * 2);
    put16(b, 0x13, FMSYS_TOTAL * 2 - 1);
    put16(b, 0x16, get16(b, 0x16) * 2);
    put16(b, 0x18, 16);
}

int fmsys_format(uint8_t* boot, uint8_t* shim)
{
    static uint8_t buf[FAT_SECS * 1024];
    unsigned c;
    int i;
    if (hw_read(0, 0, 1, 1024, buf)) return -1;
    fmsys_bpb(boot, buf);
    if (hw_read(0, 0, 2, 1024, buf) || hw_read(0, 0, 3, 1024, buf + 1024)) return -1;
    c = 2 + FMSYS_TOTAL - 1 - 2 * FAT_SECS - 192 * 32 / 1024;
    for (i = 0; i < FMSYS_SHIM / 1024; ++i) fat12_set(buf, c + i, 0xFF7);
    for (i = 0; i < 2 * FAT_SECS; ++i)
        if (hw_write(0, 0, 2 + i, 1024, buf + i % FAT_SECS * 1024)) return -1;
    return fmsys_write(boot, shim);
}
