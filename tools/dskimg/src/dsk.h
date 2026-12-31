#ifndef DSK_H_
#define DSK_H_

#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <malloc.h>

#ifndef __I86__
#define far
#define _fmalloc malloc
#define _ffree free
#define _fmemcpy memcpy
#endif

#if defined(__unix__) || defined(__APPLE__)
#include <strings.h>
#include <sys/stat.h>
#define DSK_UNIX
#define stricmp strcasecmp
#define dsk_mkdir(p) mkdir(p, 0777)
#else
#include <direct.h>
#define dsk_mkdir(p) mkdir(p)
#endif

#ifdef FM11
#define TRK_MAX   8192
#else
#define TRK_MAX   10240
#endif
#define SPT_MAX   26
#define CYL_MAX   85
#define D88_HDR   0x2B0
#define BOOT_SPT  26

typedef struct Geo {
    int cyl;
    int heads;
    int spt;
    int ss;
    int b0;
    int il;
    int bil;
    int hskew;
    int cskew;
} Geo;

typedef void (*SinkFn)(void *ud, uint8_t const* p, unsigned n);

extern int dsk_inprog;
extern int dsk_drive_kind;
extern int dsk_slow;
extern int dsk_probed_boot;
int hw_drive_kind(void);
extern int hw_status0;
extern int hw_dbg_g3, hw_dbg_len, hw_early, hw_ticks;
void          dsk_endline(void);
#define EPRINTF dsk_endline(), fprintf
int           geo_preset(char const* s, Geo *g);
int           geo_check(Geo const* g);
int           geo_by_size(uint32_t sz, Geo *g);
int           geo_boot_by_size(Geo const* g, uint32_t sz);
void          geo_print(Geo const* g, char const* how);
uint32_t geo_bytes(Geo const* g);
int           geo_bspt(Geo const* g);
unsigned      geo_trk_bytes(Geo const* g, int pseudo);
uint8_t*      dsk_trkbuf(unsigned n);
void          dsk_trkfree(uint8_t* p);
extern uint8_t* dsk_dmaspare;
uint8_t far*  dsk_farbuf(unsigned n);
int           dsk_qalloc(uint8_t far* far* tbl, int want, unsigned sz);
void          dsk_qshow(int n, int total);
int           dsk_wprot_check(char const* drv);
void          geo_set_boot(Geo *g, int n);
int           parse_boot(char const* opt, int *pseudo);
void          usage_tail(void);
void          args_slash(int argc, char **argv);
int           is_drive(char const* p);
int           dsk_drive_ok(char const* drv);
#ifdef PC98
int           hw_drive_unit(int letter);
#endif
int           ss_to_n(int ss);
char const* path_ext(char const* p);
int           ext_is(char const* p, char const* ext);
void          d88_header(uint8_t *h, Geo const* g);
uint32_t crc32_update(uint32_t crc, uint8_t const* p, unsigned n);
typedef struct DskTime { int year, mon, day, hour, min, sec; } DskTime;
void          dsk_now(DskTime *n);
void          auto_name(char *buf, char const* ext);
int           arg_value(int argc, char **argv, int *i, int optlen, char const** val);

int  defl_alloc(void);
int  defl_begin(SinkFn fn, void *ud);
void defl_push(uint8_t const* p, unsigned n);
void defl_end(void);

int  zip_open_read(FILE *fp, char *name, unsigned namemax, uint32_t *usize, int *method, uint32_t *csize);
int  inflate_stream(FILE *fp, SinkFn fn, void *ud);
void zip_write_local(FILE *fp, char const* name);
void zip_finish(FILE *fp, char const* name, uint32_t crc, uint32_t csize, uint32_t usize);

int  hw_open(char const* drv, Geo const* want);
int  hw_select(char const* drv);
int  hw_default_boot(Geo const* g);
int  hw_probe_boot(Geo const* g);
void hw_close(void);
int  hw_probe(Geo *g);
int  hw_read(int c, int h, int r, int ss, void *buf);
int  hw_write(int c, int h, int r, int ss, void const* buf);
int  hw_format(int c, int h, int nsec, uint8_t const* ids, int ss);
int  hw_fmt_prep(void);
int  hw_read_trk(int c, int h, int first, int nsec, int ss, void *buf);
int  hw_write_trk(int c, int h, int first, int nsec, int ss, void const* buf);
void hw_set_da(int da);
extern int hw_status;
void hw_set_dstep(int on);
int  hw_write_ok(Geo const* g);
int  hw_wprot(void);

int  trk_geo(Geo const* g, int c, int h, int *ss);
int  trk_same(int c, int h, int r0, int r1, int ss, uint8_t *buf);
int  geo_same(Geo const* g, uint8_t *buf);
int  geo_probe(Geo *g, uint8_t *buf);
int  geo_probe_boot(Geo const* g, uint8_t *buf);
int  trk_read(Geo const* g, int c, int h, int retry, uint8_t *buf, char *mrk, int pseudo);
int  trk_write(Geo const* g, int c, int h, uint8_t const* buf, int pseudo);
int  trk_format(Geo const* g, int c, int h, int pseudo);
int  fmt_all(Geo const* g, int pseudo);

int  fs_plain(Geo const* g);
int  fs_fm11(Geo const* g);
extern int      dsk_fs_quiet;
extern uint32_t dsk_fs_serial;

#define FMSYS_TOTAL 1216
#define FMSYS_SHIM  16384
unsigned fat12_get(uint8_t const* fat, unsigned c);
void fat12_set(uint8_t* fat, unsigned c, unsigned val);
void fmsys_geo(Geo* g);
int  fmsys_read(char const* drv, uint8_t* boot, uint8_t* shim);
int  fmsys_write(uint8_t* boot, uint8_t* shim);
void fmsys_bpb(uint8_t* boot, uint8_t const* bpb);
int  fmsys_format(uint8_t* boot, uint8_t* shim);

int  sys_run(int argc, char **argv);

#ifdef PCAT
#define DSK_DRV_LAST 'B'
#else
#define DSK_DRV_LAST 'D'
#endif
#if defined(PC98) || defined(FM11)
#define DSK_OPT_SLOW
#endif
#ifndef PCAT
#define DSK_OPT_BOOT
#endif
#ifdef __I86__
#define DSK_OPT_DA
#endif
#if defined(__I86__) || defined(LINUX)
#define DSK_OPT_IL
#endif
#ifdef FM11
#define DSK_OPT_DIAG
#define DSK_OPT_SYS
#endif

#ifdef ERR2OUT
#undef stderr
#define stderr stdout
#endif
#endif
