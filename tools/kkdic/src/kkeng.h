/* kkeng.h: kkfep conversion engine (reference for the 8088 / 6809 versions) */
#ifndef KKENG_H
#define KKENG_H

#include "kkdic.h"

#define KE_MAXY     64
#define KE_MAXSEG   16
#define KE_MAXC     48
#define KE_TXT      64
#define KE_OUT      512
#define KE_LRN      1024
#define KE_DISP     256

#define KT_RAW      0x7E

#define KK_ENTER    0x100
#define KK_BS       0x101
#define KK_ESC      0x102
#define KK_LEFT     0x103
#define KK_RIGHT    0x104
#define KK_UP       0x105
#define KK_DOWN     0x106
#define KK_TAB      0x107
#define KK_F6       0x108
#define KK_F7       0x109
#define KK_F8       0x10A
#define KK_F9       0x10B
#define KK_F10      0x10C

typedef struct KkDic {
    unsigned char const*    img;
    long                    size;
    int                     nblk;
    long                    data;
} KkDic;

typedef struct KkSeg {
    unsigned char   st;
    unsigned char   len;
    unsigned char   sel;
    unsigned char   nt;
    unsigned char   t[KE_TXT];
} KkSeg;

typedef struct KkEng {
    KkDic           dic;
    char            roma[6];
    int             nroma;
    int             alpha;
    unsigned char   y[KE_MAXY];
    int             ny;
    char            raw[KE_MAXY];
    int             nraw;
    int             conv;
    KkSeg           seg[KE_MAXSEG];
    int             nseg;
    int             focus;
    int             ncand;
    unsigned char   cn[KE_MAXC];
    unsigned char   ct[KE_MAXC][KE_TXT];
    unsigned char   out[KE_OUT];
    int             nout;
    unsigned char   lrn[KE_LRN];
    int             nlrn;
} KkEng;

int  kkd_open(KkDic* d, unsigned char const* img, long size);
unsigned char const* kkd_find(KkDic const* d, unsigned char const* r, int n, int* nc);

void kke_init(KkEng* e);
int  kke_key(KkEng* e, int key);
int  kke_busy(KkEng const* e);
int  kke_disp(KkEng const* e, unsigned char* txt, unsigned char* attr, int max, int* cur);
int  kke_text_out(unsigned char const* t, int n, unsigned char* out, int max);

#endif
