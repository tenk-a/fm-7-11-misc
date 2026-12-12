/* kkdic.h: kkfep dictionary format, kana codes, word classes, tables */
#ifndef KKDIC_H
#define KKDIC_H

#include <stddef.h>

#define KKD_HDR         256
#define KKD_BLK         1024
#define KKD_KEY         4
#define KKD_VER         1

#define KH_MAGIC        0
#define KH_VER          4
#define KH_BLKSHIFT     5
#define KH_NBLK         6
#define KH_IDXOFF       8
#define KH_DATAOFF      10
#define KH_FLAGS        12
#define KH_KEYLEN       13
#define KH_NREAD        14
#define KH_NCAND        16
#define KH_NAME         32

#define KF_LEVEL2       0x01

#define TKD_SEC         256
#define TKD_KEY         4
#define TKD_NKEY        64
#define TKD_MAXIDX      48

#define TH_MAGIC        0
#define TH_NBLK         4
#define TH_NIDX         6
#define TH_NREAD        8
#define TH_NCAND        10
#define TH_FLAGS        12
#define TH_NAME         16
#define TH_TOP          64

#define K_XA            0x01
#define K_A             0x02
#define K_U             0x06
#define K_KA            0x0B
#define K_XTU           0x23
#define K_HA            0x2F
#define K_N             0x53
#define K_CHO           0x54
#define K_VU            0x55
#define K_LAST          0x55

#define KT_KATA         0x7F

#define WC_N            0
#define WC_K5           1
#define WC_G5           2
#define WC_S5           3
#define WC_T5           4
#define WC_N5           5
#define WC_B5           6
#define WC_M5           7
#define WC_R5           8
#define WC_W5           9
#define WC_U5           10
#define WC_L5           11
#define WC_C5           12
#define WC_KS           13
#define WC_SX           14
#define WC_ZX           15
#define WC_KY           16
#define WC_MAX          17

#define KK_MAXDEF       6
#define KK_MAXEND       10

typedef struct KkDef {
    char const*     key;
    char const*     def;
} KkDef;

#define KS_VERB         0x01
#define KS_NOUN         0x02
#define KS_ONBIN        0x04
#define KS_VERBAL       0x08

typedef struct KkSeq {
    unsigned char   n;
    unsigned char   f;
    unsigned char   b[KK_MAXDEF];
} KkSeq;

typedef struct KkRoma {
    char            key[6];
    KkSeq           out;
} KkRoma;

extern char const* const g_kname[K_N];
extern KkDef const g_romadef[];
extern char const* const g_hkdef[];
extern char const* const g_enddef[WC_MAX];
extern char const* const g_fuzdef[];
extern char const* const g_wcname[WC_MAX];
extern unsigned short const g_fwascii[95];

extern KkRoma g_roma[];
extern int    g_nroma;
extern KkSeq  g_end[WC_MAX][KK_MAXEND];
extern int    g_nend[WC_MAX];
extern KkSeq  g_fuz[];
extern int    g_nfuz;
extern KkSeq  g_hk[0x3D];
extern unsigned short g_hkrev[K_LAST + 1];

int  kk_tab_init(void);
int  kk_def_parse(char const* def, unsigned char* out, int max);

int  kk_voice(int k, int mark);
int  kk_text_sjis(unsigned char const* t, int n, unsigned char* out, int max);
int  kk_text_kata(unsigned char const* t, int n, unsigned char* out, int max);
int  kk_text_hkata(unsigned char const* t, int n, unsigned char* out, int max);
int  kk_jis_level(unsigned int jis);
unsigned int kk_sjis_jis(unsigned int c);
unsigned int kk_jis_sjis(unsigned int j);

#endif
