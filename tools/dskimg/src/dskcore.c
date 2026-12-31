#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include <stdlib.h>
#ifdef __I86__
#include <dos.h>
#else
#include <time.h>
#endif
#include <stdint.h>
#include "dsk.h"

static struct { char const* name; int cyl, spt, ss; } const presets[] = {
    {"2d",   40,  9,  512}, {"320",  40, 16,  256},
    {"360",  40,  9,  512},
    {"2dd",  80,  9,  512}, {"640",  80, 16,  256},
    {"720",  80,  9,  512},
    {"2hc",  80, 15,  512}, {"1232", 77,  8, 1024},
    {"1280", 80,  8, 1024},
    {"2hd26",77, 26,  256}, {"1025", 77, 26,  256},
    {"1440", 80, 18,  512},
    {"1200", 80, 15,  512},
    {"2d256", 40, 16, 256}, {"2d512", 40, 9, 512},
    {"2dd256", 80, 16, 256}, {"2dd512", 80, 9, 512},
    {"2hd256", 77, 26, 256}, {"2hd512", 80, 15, 512}, {"2hd1024", 77, 8, 1024}, {"2hdjp", 77, 8, 1024},
    {0, 0, 0, 0}
};

int dsk_inprog;
int dsk_drive_kind;
int dsk_slow;
int dsk_probed_boot;
int hw_status0;
int hw_dbg_g3, hw_dbg_len, hw_early, hw_ticks;

void dsk_endline(void)
{
    if (dsk_inprog) { putchar(10); dsk_inprog = 0; }
}

int geo_preset(char const* s, Geo *g)
{
    int i;
    if (stricmp(s, "2hd") == 0) s = dsk_drive_kind == 1 ? "2hc" : "1440";
    for (i = 0; presets[i].name; ++i) {
        if (stricmp(s, presets[i].name) == 0) {
            g->cyl = presets[i].cyl; g->heads = 2;
            g->spt = presets[i].spt; g->ss = presets[i].ss; g->b0 = 0;
            return 0;
        }
    }
    return -1;
}

int geo_bspt(Geo const* g)
{
    if (!g->b0) return g->spt;
    if (g->b0 == 128) return BOOT_SPT;
    return g->spt * g->ss / g->b0;
}

unsigned geo_trk_bytes(Geo const* g, int pseudo)
{
    unsigned n = (unsigned)g->spt * (unsigned)g->ss;
    unsigned b = g->b0 ? (unsigned)geo_bspt(g) * (unsigned)((pseudo && g->b0 == 128) ? 256 : g->b0) : 0;
    return b > n ? b : n;
}

uint8_t* dsk_dmaspare;
static uint8_t* s_spown;

#ifdef __I86__
static uint32_t dma_room(void const* p)
{
    uint32_t a = ((uint32_t)FP_SEG((void const far*)p) << 4) + FP_OFF((void const far*)p);
    return 0x10000UL - (a & 0xFFFFUL);
}
#endif

uint8_t* dsk_trkbuf(unsigned n)
{
    uint8_t* p = (uint8_t*)malloc(n);
#ifdef __I86__
    uint8_t* pad;
    uint8_t* q;
    if (!p || n <= dma_room(p)) return p;
    free(p);
    pad = (uint8_t*)malloc((unsigned)dma_room(p));
    q = pad ? (uint8_t*)malloc(n) : 0;
    if (pad) free(pad);
    if (q && n <= dma_room(q)) return q;
    if (q) free(q);
    p = (uint8_t*)malloc(n + 1024);
    if (p && n > dma_room(p) && !dsk_dmaspare) {
        dsk_dmaspare = p + n;
        s_spown = p;
        return p;
    }
    if (p) free(p);
    p = (uint8_t*)malloc(n);
#endif
    return p;
}

void dsk_trkfree(uint8_t* p)
{
    if (p && p == s_spown) { dsk_dmaspare = 0; s_spown = 0; }
    free(p);
}

uint8_t far* dsk_farbuf(unsigned n)
{
    uint8_t far* p = (uint8_t far*)_fmalloc(n);
#ifdef __I86__
    uint8_t far* pad;
    uint32_t room;
    if (!p) return 0;
    room = 0x10000UL - ((((uint32_t)FP_SEG(p) << 4) + FP_OFF(p)) & 0xFFFFUL);
    if (n <= room) return p;
    _ffree(p);
    pad = (uint8_t far*)_fmalloc((unsigned)room);
    p = (uint8_t far*)_fmalloc(n);
    if (pad) _ffree(pad);
    if (p && n > 0x10000UL - ((((uint32_t)FP_SEG(p) << 4) + FP_OFF(p)) & 0xFFFFUL)) {
        _ffree(p);
        p = 0;
    }
#endif
    return p;
}

int dsk_qalloc(uint8_t far* far* tbl, int want, unsigned sz)
{
    int n = 0;
    while (n < want && (tbl[n] = (uint8_t far*)_fmalloc(sz)) != 0) ++n;
    return n;
}

void dsk_qshow(int n, int total)
{
    dsk_endline();
    if (n >= total) printf("track buffer: %d track(s) (the whole disk)\n", n);
    else if (n > 0) printf("track buffer: %d of %d track(s)\n", n, total);
    else printf("track buffer: none (each track is written as it is read)\n");
    fflush(stdout);
}

int dsk_wprot_check(char const* drv)
{
    int wp = hw_wprot();
    if (wp > 0) EPRINTF(stderr, "error: the disk in %s is write protected\n", drv);
    return wp > 0;
}

void geo_set_boot(Geo *g, int n)
{
    g->b0 = (n == g->ss && n != 128) ? 0 : n;
}

int parse_boot(char const* opt, int *pseudo)
{
#ifdef DSK_OPT_BOOT
    if (strcmp(opt, "--noboot") == 0) return -1;
    if (strcmp(opt, "--boot128") == 0) return 128;
    if (strcmp(opt, "--boot128p") == 0) { *pseudo = 1; return 128; }
#else
    (void)opt; (void)pseudo;
#endif
    return 0;
}

void usage_tail(void)
{
#ifdef DSK_OPT_BOOT
    fputs("  -1, --boot128      first track 26 x 128 (FM-11 2HD: F-BASIC, OS-9, FLEX)\n"
          "  -n, --noboot       first track is like the others\n"
          "                     (default: as in the source disk or image)\n", stderr);
#endif
#ifdef DSK_OPT_SLOW
    fputs("  --slow             one sector per command (no whole-track I/O)\n", stderr);
#endif
#ifdef DSK_OPT_DA
    fputs("  --da<hex>          force BIOS device address\n", stderr);
#endif
}

void args_slash(int argc, char **argv)
{
#ifdef DSK_UNIX
    (void)argc; (void)argv;
#else
    int i;
    for (i = 1; i < argc; ++i)
        if (argv[i][0] == 47 && argv[i][1] && argv[i][1] != 47) argv[i][0] = 45;
#endif
}

int is_drive(char const* p)
{
    return p[0] && p[1] == 58 && !p[2];
}

int dsk_drive_ok(char const* drv)
{
#if defined(PC98)
    int i, n = 0;
    if (is_drive(drv) && isalpha((uint8_t)drv[0]) && hw_drive_unit(toupper((uint8_t)drv[0]) - 'A') >= 0) return 1;
    EPRINTF(stderr, "error: '%s' is not a floppy disk drive (", drv);
    for (i = 0; i < 26; ++i)
        if (hw_drive_unit(i) >= 0) EPRINTF(stderr, "%s%c:", n++ ? " " : "", 'A' + i);
    EPRINTF(stderr, ")\n");
    return 0;
#elif defined(__I86__)
    if (is_drive(drv) && toupper((uint8_t)drv[0]) >= 'A' && toupper((uint8_t)drv[0]) <= DSK_DRV_LAST) return 1;
    EPRINTF(stderr, "error: '%s' is not a floppy disk drive (A: to %c:)\n", drv, DSK_DRV_LAST);
    return 0;
#else
    (void)drv;
    return 1;
#endif
}

uint32_t geo_bytes(Geo const* g)
{
    return (uint32_t)g->cyl * g->heads * g->spt * g->ss - (g->b0 ? (uint32_t)g->spt * g->ss - (uint32_t)geo_bspt(g) * g->b0 : 0UL);
}

int geo_by_size(uint32_t sz, Geo *g)
{
    int i, b0;
    for (b0 = 0; b0 <= 128; b0 += 128) {
        for (i = 0; presets[i].name; ++i) {
            g->cyl = presets[i].cyl; g->heads = 2;
            g->spt = presets[i].spt; g->ss = presets[i].ss; g->b0 = b0;
            if (geo_bytes(g) == sz) return 0;
            if (g->cyl == 80 && g->spt == 15) {
                g->cyl = 77;
                if (geo_bytes(g) == sz) return 0;
            }
        }
    }
    g->b0 = 0;
    return -1;
}

int geo_boot_by_size(Geo const* g, uint32_t sz)
{
    Geo t = *g;
    geo_set_boot(&t, 128);
    return geo_bytes(&t) == sz ? 128 : 0;
}

void geo_print(Geo const* g, char const* how)
{
    printf("format (%s): %d cyl x %d x %d sect x %d bytes", how, g->cyl, g->heads, g->spt, g->ss);
    if (g->b0 == 128) printf(", T00 %d x 128 FM", BOOT_SPT);
    printf("\n");
    fflush(stdout);
}

int geo_check(Geo const* g)
{
    if (g->ss != 256 && g->ss != 512 && g->ss != 1024) return -1;
    if (g->cyl < 1 || g->cyl > CYL_MAX) return -1;
    if (g->heads < 1 || g->heads > 2) return -1;
    if (g->spt < 1 || g->spt > SPT_MAX) return -1;
    if ((long)g->spt * g->ss > TRK_MAX) return -1;
    return 0;
}

int ss_to_n(int ss)
{
    return ss == 128 ? 0 : ss == 256 ? 1 : ss == 512 ? 2 : ss == 1024 ? 3 : -1;
}

char const* path_ext(char const* p)
{
    char const* e = strrchr(p, '.');
    char const* s1 = strrchr(p, '/');
    char const* s2 = strrchr(p, 92);
    if (s2 > s1) s1 = s2;
    if (!e || (s1 && e < s1)) return "";
    return e + 1;
}

int ext_is(char const* p, char const* ext)
{
    return stricmp(path_ext(p), ext) == 0;
}

static void put32(uint8_t *p, uint32_t v)
{
    p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8);
    p[2] = (uint8_t)(v >> 16); p[3] = (uint8_t)(v >> 24);
}

void d88_header(uint8_t *h, Geo const* g)
{
    int i, ntrk = g->cyl * g->heads;
    uint32_t trksz = (uint32_t)g->spt * (16 + g->ss);
    uint32_t trk0 = g->b0 ? (uint32_t)geo_bspt(g) * (16 + g->b0) : trksz;
    memset(h, 0, D88_HDR);
#ifdef FM11
    memcpy(h, "FM-11 FDD", 9);
#endif
    h[0x1B] = (uint8_t)((g->cyl <= 42 && g->ss < 1024) ? 0x00
              : (g->ss == 1024 || g->spt > 16 || (g->ss == 512 && g->spt > 9)) ? 0x20 : 0x10);
    put32(h + 0x1C, D88_HDR + trk0 + trksz * (ntrk - 1));
    for (i = 0; i < ntrk && i < 164; ++i)
        put32(h + 0x20 + i * 4, i ? D88_HDR + trk0 + trksz * (i - 1) : D88_HDR);
}

void dsk_now(DskTime *n)
{
#ifdef __I86__
    struct dosdate_t d;
    struct dostime_t t;
    _dos_getdate(&d);
    _dos_gettime(&t);
    n->year = d.year; n->mon = d.month; n->day = d.day;
    n->hour = t.hour; n->min = t.minute; n->sec = t.second;
#else
    time_t t = time(0);
    struct tm *tm = localtime(&t);
    n->year = tm->tm_year + 1900; n->mon = tm->tm_mon + 1; n->day = tm->tm_mday;
    n->hour = tm->tm_hour; n->min = tm->tm_min; n->sec = tm->tm_sec;
#endif
}

void auto_name(char *buf, char const* ext)
{
    static char const dig[] = "0123456789abcdefghijklmn";
    DskTime n;
    dsk_now(&n);
    sprintf(buf, "%02d%c%02d%c%02d.%s", n.year % 100, dig[n.mon],
            n.day, dig[n.hour], n.min, ext);
}

int arg_value(int argc, char **argv, int *i, int optlen, char const** val)
{
    char const* p = argv[*i] + optlen;
    if (*p == '=' || *p == ':') ++p;
    if (*p == 0 && *i + 1 < argc) {
        char const* n = argv[*i + 1];
        int len = (int)strlen(n);
        if (n[0] != '-' && !(len == 2 && n[1] == ':')) {
            ++*i;
            p = n;
        }
    }
    *val = p;
    return *p != 0;
}
