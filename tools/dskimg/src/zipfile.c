#include <stdio.h>
#include <string.h>
#include <setjmp.h>
#include <stdint.h>
#include "dsk.h"

/* ---- zip container ---- */

static unsigned rd16(FILE *fp) { unsigned v = (unsigned)(getc(fp) & 0xff); v |= (unsigned)(getc(fp) & 0xff) << 8; return v; }
static uint32_t rd32(FILE *fp) { uint32_t v = rd16(fp); v |= (uint32_t)rd16(fp) << 16; return v; }
static void wr16(FILE *fp, unsigned v) { putc(v & 0xff, fp); putc((v >> 8) & 0xff, fp); }
static void wr32(FILE *fp, uint32_t v) { wr16(fp, (unsigned)(v & 0xffff)); wr16(fp, (unsigned)(v >> 16)); }

static unsigned z_time, z_date;

int zip_open_read(FILE *fp, char *name, unsigned namemax, uint32_t *usize, int *method, uint32_t *csize)
{
    unsigned flags, nlen, xlen;
    if (rd32(fp) != 0x04034b50UL) return -1;
    rd16(fp);
    flags = rd16(fp);
    *method = (int)rd16(fp);
    rd32(fp);
    rd32(fp);
    *csize = rd32(fp);
    *usize = rd32(fp);
    nlen = rd16(fp);
    xlen = rd16(fp);
    if (nlen >= namemax) return -1;
    if (fread(name, 1, nlen, fp) != nlen) return -1;
    name[nlen] = 0;
    fseek(fp, (long)xlen, SEEK_CUR);
    if (*method != 8 && (*method != 0 || (flags & 8))) return -1;
    return 0;
}

void zip_write_local(FILE *fp, char const* name)
{
    DskTime n;
    dsk_now(&n);
    z_time = (unsigned)((n.hour << 11) | (n.min << 5) | (n.sec >> 1));
    z_date = (unsigned)(((n.year - 1980) << 9) | (n.mon << 5) | n.day);
    wr32(fp, 0x04034b50UL); wr16(fp, 20); wr16(fp, 0); wr16(fp, 8);
    wr16(fp, z_time); wr16(fp, z_date);
    wr32(fp, 0); wr32(fp, 0); wr32(fp, 0);
    wr16(fp, (unsigned)strlen(name)); wr16(fp, 0);
    fwrite(name, 1, strlen(name), fp);
}

void zip_finish(FILE *fp, char const* name, uint32_t crc, uint32_t csize, uint32_t usize)
{
    long cdpos, cdend;
    unsigned nlen = (unsigned)strlen(name);
    fseek(fp, 14L, SEEK_SET);
    wr32(fp, crc); wr32(fp, csize); wr32(fp, usize);
    fseek(fp, 0L, SEEK_END);
    cdpos = ftell(fp);
    wr32(fp, 0x02014b50UL); wr16(fp, 20); wr16(fp, 20); wr16(fp, 0); wr16(fp, 8);
    wr16(fp, z_time); wr16(fp, z_date);
    wr32(fp, crc); wr32(fp, csize); wr32(fp, usize);
    wr16(fp, nlen); wr16(fp, 0); wr16(fp, 0); wr16(fp, 0); wr16(fp, 0);
    wr32(fp, 0); wr32(fp, 0);
    fwrite(name, 1, nlen, fp);
    cdend = ftell(fp);
    wr32(fp, 0x06054b50UL); wr16(fp, 0); wr16(fp, 0); wr16(fp, 1); wr16(fp, 1);
    wr32(fp, (uint32_t)(cdend - cdpos));
    wr32(fp, (uint32_t)cdpos); wr16(fp, 0);
}
