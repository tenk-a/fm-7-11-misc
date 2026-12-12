/* tkk.h: tkk, the tiny kana-kanji engine (longest match, one segment, TKK1 dictionary) */
#ifndef TKK_H
#define TKK_H

#include "kkeng.h"

#define TK_MAXY     32
#define TK_DMAX     15
#define TK_CB       255
#define TK_OUT      80
#define TK_DISP     128
#define TK_TAB      512
#define TK_LRN      255

typedef struct TkDic {
    unsigned char const*    img;
    long                    size;
    int                     nblk;
    int                     nidx;
} TkDic;

typedef struct TkEng {
    TkDic           dic;
    unsigned char   roma[4];
    int             nroma;
    int             alpha;
    unsigned char   y[TK_MAXY];
    int             ny;
    int             conv;
    int             len;
    int             sel;
    int             nc;
    int             ih;
    int             ik;
    unsigned char   cb[TK_CB];
    int             ncb;
    unsigned char   out[TK_OUT];
    int             nout;
    unsigned char   lrn[TK_LRN];
    int             nlrn;
} TkEng;

extern unsigned char g_tktab[TK_TAB];
extern int g_tk_n;
extern int g_tk_set;
extern int g_tk_hk;
extern int g_tk_hkp;
extern int g_tk_fw;

int  tkd_open(TkDic* d, unsigned char const* img, long size);
unsigned char const* tkd_find(TkDic const* d, unsigned char const* r, int n, int* nc);
int  tkd_longest(TkDic const* d, unsigned char const* r, int n);

int  tkk_tab_init(void);
void tkk_init(TkEng* e);
int  tkk_key(TkEng* e, int key);
int  tkk_busy(TkEng const* e);
int  tkk_disp(TkEng const* e, unsigned char* txt, unsigned char* attr, int max, int* cur);

#endif
