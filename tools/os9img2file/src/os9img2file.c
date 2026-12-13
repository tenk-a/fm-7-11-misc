/**
 *  @file   os9fdimg.c
 *  @brief  OS9 FDD Image -> Win32 ファイルコンバータ
 *  @note
 *  	getos9
 *  	  OS9 -> MSDOS ファイルコンバータ Copyright (c) 1989,1990,1992 by keiji murakami
 *  	を改造して fdd読み取り機能を外し、ファイル名のdos8.3形式変換を無しにしたもの。
 *  	元ソースは pc98版でなく、それを改造されたpc-at(by Gigo)版がベース。
 *
 *  	2006 modified by tenk* (Masashi KITAMURA)
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <assert.h>
#include <time.h>
#include <stdint.h>
#include <stdarg.h>
#define PROG_NAME "os9img2file"
#include "../common/zipmem.h"
#include "../common/sjisname.h"

#ifdef _MSC_VER
# include <sys/utime.h>
#else
# include <utime.h>
#endif

#ifdef _WIN32	    // for win32
# include <io.h>
# include <direct.h>
# define  DIR_SEP_STR	    "\\"
#else	    	    // gcc for linux
# include <unistd.h>
# include <sys/stat.h>
# include <sys/types.h>
# define  DIR_SEP_STR	    "/"
#endif



// ---------------------------------------------------------------------------

#define inline	    	__inline
typedef signed	 char	Sint8;
typedef unsigned char	Uint8;
typedef int 	    	Sint32;
typedef unsigned int	Uint32;
typedef unsigned short	Uint16;

#define ISKANJI(c)  	((Uint8)(c) >= 0x81 && ((Uint8)(c) <= 0x9F || ((Uint8)(c) >= 0xE0 && (Uint8)(c) <= 0xFC)))


/// 更新後のアドレスを返す文字列コピー.
inline char *os9_stpcpy(char *d, const char *s)
{
    while ((*d++ = *s++) != 0)
    	;
    return (--d);
}



/// ファイルの日付時間を設定. yy:西暦(1900以降) mm:1-12 dd:1-31 hh:0-23 min:0-59 sec:0-61
void setFileDate(const char *fname, int yy, int mm, int dd, int hh, int min, int sec)
{
    struct utimbuf  utb;
    struct tm	    tms;
    time_t  	    t;

  #ifdef MY_DISK    // 時間設定を失敗してたディスクを適当にごまかす.
    if (yy <= 1900 && mm >= 80) {
    	yy = 1900+mm;
    	mm = dd;
    	if (mm < 1 || mm > 12) {
    	    mm = 1;
    	    dd = 1;
    	} else {
    	    dd = hh;
    	}
    	if (dd < 0 || dd > 31)
    	    dd = 1;
    	hh  = 0;
    	min = 0;
    	sec = 0;
    }
  #endif

    assert( fname != NULL && fname[0] );
    assert(yy >= 1900);

    if (mm < 1 || mm > 12)  mm	= 1;
    if (dd < 1 || dd > 31)  dd	= 1;
    if ((Uint32)hh  >= 24)  hh	= 0;
    if ((Uint32)min >= 60)  min = 0;
    if ((Uint32)sec >= 62)  sec = 0;

    tms.tm_sec	 = sec;
    tms.tm_min	 = min;
    tms.tm_hour  = hh;
    tms.tm_mday  = dd;
    tms.tm_mon	 = mm - 1;  	    // なんで 0オリジンやねん(T T)
    tms.tm_year  = yy - 1900;
    tms.tm_wday  = -1;
    tms.tm_yday  = -1;
    tms.tm_isdst = -1;

    t = mktime(&tms);
    utb.actime	= t;
    utb.modtime = t;
    utime( fname, &utb );
}



/// ファイルサイズを取得.
Uint32	getFileSize(const char *fname)
{
    Uint32  l;
    FILE    *fp;
    assert( fname != NULL && fname[0] );
    fp = fopen(fname, "rb");
    if (fp == NULL)
    	return 0;
    //x l = filelength( fileno(fp) );
    fseek(fp, 0, SEEK_END);
    l = ftell(fp);
    fclose(fp);
    return l;
}



// ---------------------------------------------------------------------------

/* ディスクＩ／Ｏ */

int 	    disk_offset;
int 	    disk_size	  = 0;
static unsigned char *disk_buf	  = 0;	/* the whole image in memory (raw: the file, D88: the sectors one after another) */
static int   disk_pos	  = 0;
static char *disk_errSect = 0;	/* one byte for every 256 bytes: 1 = error sector */
static int   disk_d88	  = 0;
static const char *imi_text = 0;/* text of the .imi (or NULL) */
static unsigned char *imh_text = 0;
static size_t imh_len = 0;

static unsigned le32x(const unsigned char *p) { return p[0] | p[1] << 8 | p[2] << 16 | (unsigned)p[3] << 24; }

/* a D88 / D77 container: the size in the header is the file size, the first track offset is right after the table */
static int d88_check(const unsigned char *b, size_t n)
{
    unsigned first;
    if (n < 0x2B0) return 0;
    if (le32x(b + 0x1C) != n) return 0;
    first = le32x(b + 0x20);
    return first >= 0x2B0 && first < n;
}

/* the sectors of a D88 one after another (every track by sector number); the error sectors (status != 0) -> disk_errSect */
static void d88_flatten(const unsigned char *b, size_t n)
{
    unsigned char *out = (unsigned char *)malloc(n);
    char *bad = (char *)calloc(1, (n >> 8) + 2);
    size_t o = 0;
    int t;
    for (t = 0; t < 164; t++) {
    	unsigned off = le32x(b + 0x20 + t*4), p, end = n;
    	unsigned nsec = 0, i;
    	struct { unsigned r, pos, len; int st; } sec[64];
    	int ns = 0, j, k;
    	if (off == 0 || off >= n) continue;
    	p = off;
    	if (p + 16 > n) continue;
    	nsec = b[p+4] | b[p+5] << 8;
    	for (i = 0; i < nsec && p + 16 <= end && ns < 64; i++) {
    	    unsigned len = b[p+14] | b[p+15] << 8;
    	    if (p + 16 + len > end) break;
    	    sec[ns].r = b[p+2]; sec[ns].pos = p + 16; sec[ns].len = len; sec[ns].st = b[p+8] != 0;
    	    ns++;
    	    p += 16 + len;
    	}
    	for (j = 1; j < ns; j++) {	/* sort by sector number (stable) */
    	    unsigned r = sec[j].r, ps = sec[j].pos, l = sec[j].len; int st = sec[j].st;
    	    for (k = j - 1; k >= 0 && sec[k].r > r; k--) sec[k+1] = sec[k];
    	    sec[k+1].r = r; sec[k+1].pos = ps; sec[k+1].len = l; sec[k+1].st = st;
    	}
    	for (j = 0; j < ns; j++) {
    	    memcpy(out + o, b + sec[j].pos, sec[j].len);
    	    if (sec[j].st) {
    	    	size_t q;
    	    	for (q = o >> 8; q <= (o + sec[j].len - 1) >> 8; q++) bad[q] = 1;
    	    }
    	    o += sec[j].len;
    	}
    }
    disk_buf = out; disk_size = (int)o; disk_errSect = bad; disk_d88 = 1;
}

static int ends_with(const char *name, const char *ext)
{
    size_t a = strlen(name), b = strlen(ext);
    size_t i;
    if (a < b) return 0;
    for (i = 0; i < b; i++) if ((name[a-b+i] | 0x20) != (ext[i] | 0x20)) return 0;
    return 1;
}

/// open the image: raw, D88 / D77, or a zip (image + .imh + .imi)
void v_disk_prepare(const char *dname)
{
    size_t n = 0;
    if (disk_buf) return;
    unsigned char *b = slurp(dname, &n);
    if (b == NULL) {
    	fprintf(stderr, "can't open : %s\n", dname);
    	exit(1);
    }
    if ((n >= 4 && b[0] == 'P' && b[1] == 'K') || ends_with(dname, ".zip")) {
    	int i;
    	unsigned char *img = NULL; size_t imglen = 0;
    	if (!zip_open(dname)) die("%s: no files in the zip", dname);
    	for (i = 0; i < z_n; i++) {
    	    const char *nm = z_ent[i].name;
    	    size_t l;
    	    if (ends_with(nm, ".imh")) imh_text = zip_get(&z_ent[i], &imh_len);
    	    else if (ends_with(nm, ".imi")) imi_text = (const char *)zip_get(&z_ent[i], &l);
    	    else if (!img && nm[strlen(nm)-1] != '/') img = zip_get(&z_ent[i], &imglen);
    	}
    	if (!img) die("%s: no image in the zip", dname);
    	free(b); b = img; n = imglen;
    }
    if (d88_check(b, n)) {
    	d88_flatten(b, n);
    	free(b);
    } else {
    	disk_buf = b; disk_size = (int)n;
    	disk_errSect = (char *)calloc(1, (disk_size+255) >> 8);
    }
}

/// LSN 0 looks right at this sector (of 256 bytes): DD.TOT, DD.TKS, DD.MAP, DD.BIT, DD.DIR fit the image
static int lsn0_ok(int off)
{
    const unsigned char *p;
    unsigned tot, tks, map, bit, dir;
    if (off < 0 || (off + 1) * 256 > disk_size) return 0;
    p = disk_buf + off * 256;
    tot = p[0] << 16 | p[1] << 8 | p[2];
    tks = p[3];
    map = p[4] << 8 | p[5];
    bit = p[6] << 8 | p[7];
    dir = p[8] << 16 | p[9] << 8 | p[10];
    return tot > 0 && tks > 0 && tks <= 64 && map > 0 && bit > 0 && dir > 0 && dir < tot
    	&& (long)(off + tot) * 256 <= (long)disk_size + 64L * 256;
}

static const char *imi_find(const char *sect, const char *key);

/// set the volume offset (the image is loaded first)
void v_disk_open(const char *dname, int offset)
{
    v_disk_prepare(dname);
    if (offset < 0) {
    	const char *vo = imi_find("volume", "offset");
    	long v = vo ? strtol(vo, 0, 0) : -1;
    	if (v >= 0 && (v & 255) == 0 && lsn0_ok((int)(v >> 8)))
    	    offset = (int)(v >> 8);
    }
    if (offset < 0) {
    	static const int cand[] = { 0, 39, 32, 52 };
    	int i;
    	offset	= 16*2;
    	if (disk_size >= 70*2*26*256)	// 適当に 1M以上あれば 2hd とみなす.
    	    offset = 0x27;  	    	// FM-11 2HD: track 0 26*128 + track 1 26*256
    	if (!lsn0_ok(offset))
    	    for (i = 0; i < (int)(sizeof cand / sizeof cand[0]); i++)
    	    	if (lsn0_ok(cand[i])) { offset = cand[i]; break; }
    }
    disk_offset = offset*256;
    disk_pos = 0;
}



/// error sectors: the characters of an .imh text ('.' good, 'x' error), one for every physical sector.
/// The sector size: sector_bytes of the .imi, else the image size / the number of characters.
static void imh_apply(const unsigned char *t, size_t len, int ssz)
{
    size_t i, nch = 0;
    int n = 0, per;
    for (i = 0; i < len; i++) if (t[i] == '.' || t[i] == 'x') nch++;
    if (nch == 0) return;
    if (ssz <= 0) {
    	ssz = (int)(disk_size / nch);
    	if (ssz < 128 || ssz > 4096 || (ssz & (ssz - 1)) || (size_t)ssz * nch != (size_t)disk_size) ssz = 256;
    }
    per = ssz >= 256 ? ssz >> 8 : 1;
    for (i = 0; i < len; i++) {
    	int k;
    	if (t[i] != '.' && t[i] != 'x') continue;
    	if (t[i] == 'x') {
    	    for (k = 0; k < per; k++)
    	    	if (((size_t)n * per + k) < (size_t)((disk_size+255) >> 8)) disk_errSect[(size_t)n * per + k] = 1;
    	}
    	n++;
    }
}

static const char *imi_find(const char *sect, const char *key)
{
    const char *p = imi_text;
    size_t kl = strlen(key);
    int in = 0;
    if (!p) return NULL;
    while (*p) {
    	const char *e = strchr(p, '\n');
    	size_t l = e ? (size_t)(e - p) : strlen(p);
    	if (*p == '[') in = (strncmp(p + 1, sect, strlen(sect)) == 0 && p[1 + strlen(sect)] == ']');
    	else if (in && l > kl && strncmp(p, key, kl) == 0 && p[kl] == '=') return p + kl + 1;
    	if (!e) break;
    	p = e + 1;
    }
    return NULL;
}

static int imi_get(const char *sect, const char *key)
{
    const char *s = imi_find(sect, key);
    return s ? atoi(s) : 0;
}

static void imi_str(const char *sect, const char *key, char *out, size_t sz)
{
    const char *s = imi_find(sect, key);
    size_t n = 0;
    if (s) {
    	while (s[n] && s[n] != '\r' && s[n] != '\n' && s[n] != ';' && n + 1 < sz)
    	    n++;
    	while (n > 0 && (s[n-1] == ' ' || s[n-1] == '\t'))
    	    n--;
    	memcpy(out, s, n);
    }
    out[n] = '\0';
}

/// sector error information: a file (.imh), the .imh of the zip, or IMAGE.imh next to the image
void v_disk_readErrSectInfo(const char *fname)
{
    size_t len = 0;
    unsigned char *t = fname ? slurp(fname, &len) : NULL;
    int ssz = imi_get("imh", "sector_bytes");
    if (!ssz) ssz = imi_get("geometry", "sector_bytes");
    if (!t && imh_text) { t = imh_text; len = imh_len; }
    if (!t) return;
    if (!disk_d88) imh_apply(t, len, ssz);
    else imh_apply(t, len, ssz);	/* the D88 status bytes are in already; the .imh adds to them */
}

/// -iIMI: the information file
void v_disk_readImi(const char *fname)
{
    size_t len = 0;
    imi_text = (const char *)slurp(fname, &len);
}



/// ディスク内の絶対位置へシーク.
int v_disk_seek(Sint32 pos)
{
    Sint32 ofs = pos + disk_offset;

    disk_pos = ofs;
    if (ofs > disk_size) {
    	fprintf(stderr, "\tbad seek (%d)\n", ofs);
    	return 0;
    }
    return 1;
}



static unsigned g_errN, g_errLast = (unsigned)-1;
static Sint32  g_errFirst[4];
static int     o_skipbad, o_quiet;
static unsigned n_files, n_dirs, n_bad;

/// 現在位置から読み込む.
void v_disk_read(void *buf, int sz)
{
    // エラーセクタ情報があるなら、セクタエラーをチェック.
    if (disk_errSect && disk_pos >= 0 && disk_pos < disk_size) {
    	Sint32	pos    = disk_pos;
    	Sint32	posEnd = (pos + sz < disk_size ? pos + sz : disk_size) - 1;
    	posEnd >>= 8;
    	for (pos >>= 8; pos <= posEnd; ++pos) {
    	    if (disk_errSect[pos] && (unsigned)pos != g_errLast) {
    	    	g_errLast = (unsigned)pos;
    	    	if (g_errN < 4) g_errFirst[g_errN] = pos;
    	    	++g_errN;
    	    }
    	}
    }

    if (disk_pos < 0 || disk_pos >= disk_size) { memset(buf, 0, sz); return; }
    if (disk_pos + sz > disk_size) { memset(buf, 0, sz); sz = disk_size - disk_pos; }
    memcpy(buf, disk_buf + disk_pos, sz);
    disk_pos += sz;
}



/// ディスクアクセスの終了.
void v_disk_close(void)
{
    if (disk_buf)
    	free( disk_buf );
    disk_buf = NULL;

    if (disk_errSect)
    	free( disk_errSect );
    disk_errSect = NULL;
}





// ---------------------------------------------------------------------------

/* ＯＳ９ファイルシステム */

/// os9/09でのファイル名の文字数.
#define OS9MAXNAME  	29


typedef Uint8	    	BigEnd24[3];
#define b3toUint32(b)	(((b)[0] << 16) | ((b)[1] << 8) | (b)[2])



/// ディレクトリ・エントリ. 32バイト.
struct DirSlot {
    char    	fname[OS9MAXNAME];
    BigEnd24	lsn;
};
typedef struct DirSlot	    DirSlot;


/// ディレクトリ・セグメント管理.
struct FileSeg {
    BigEnd24	lsn;
    Uint8   	ss[2];
};
typedef struct FileSeg	    FileSeg;



#define B_DIR	    0x80

/// os9 ファイル・ディスクリプタ.
struct OS9_FILE_D {
    Uint8   	at; 	    	    	///< 属性.
    Uint8   	posH[2];    	    	///< 位置. 上位2バイト.
    Uint8   	yy, mm, dd, hh, min;	///< 日付情報.
    Uint8   	sn, cpos;
    BigEnd24	fsize;	    	    	///< ファイルサイズ.
    char    	spos;
    Uint8   	posL[2];    	    	///< 位置. 下位2バイト.
    FileSeg 	seglst[48]; 	    	///< ファイルセグメント.
};
typedef struct OS9_FILE_D   OS9_FILE_D;



/// ルートセクタの位置を強制的に変更する場合(壊れディスクのサルベージでサブディレクトリを指定したい場合向け).
Uint32	    os9rootSct	   = 0;
static int  o_rootSet;
OS9_FILE_D *os9root;	    	    	///< ルートディレクトリ情報.


int 	    os9KanjiRBF_sw = 0;     	///< 漢字RBF 用FDD の時onにすること.


/// os9ファイルディスクリプタから、位置情報を取得.
static inline int   OF9_FILE_D_getPos( OS9_FILE_D *fp )
{
    return (fp->posH[0] << 24) | (fp->posH[1] << 16) | (fp->posL[0] << 8) | fp->posL[1];
}



/// os9ファイルディスクリプタに、位置情報を設定.
static inline void  OF9_FILE_D_setPos( OS9_FILE_D *fp, int pos )
{
    fp->posH[0] = (Uint8)(pos >> 24);
    fp->posH[1] = (Uint8)(pos >> 16);
    fp->posL[0] = (Uint8)(pos >>  8);
    fp->posL[1] = (Uint8)pos;
}



/// ファイルセグメントのサイズ情報を取得.
static inline int   FileSeg_setSS( const FileSeg *seg )
{
    return (seg->ss[0] << 8) | seg->ss[1];
}



/// ファイルセグメントの位置情報を取得.
static inline int   FileSeg_getLSN( const FileSeg *seg )
{
    return b3toUint32( seg->lsn );
}



/// os9ファイル名データをc文字列にして返す. buf[]は OS9MAXNAME+1以上の領域があること.
char   *os9_toStr(char buf[], const char *s)
{
    int     	c;
    int     	i = 0;

    if (os9KanjiRBF_sw) {
    	while (*s && i < OS9MAXNAME) {
    	    c = *(Uint8 *)s++;
    	    if (*s == 0 || i == OS9MAXNAME-1) { // 次の文字が'\0'なら終わりなので、終端ビットを消す.
    	    	c &= 0x7f;
    	    } else if (ISKANJI(c)) {
    	    	buf[i++] = (char)c;
    	    	c   	 = *s++;
    	    }
    	    buf[i++] = (char)c;
    	}
    } else {
    	// 最上位ビットが立っていたら(負数になったら)終わり.
    	while (*(Sint8 *)s > 0 && i < OS9MAXNAME) {
    	    c	     = *s++;
    	    buf[i++] = (char)c;
    	}
    	c = *s;
    	buf[i++] = (char)(c & 0x7f);
    }
    buf[i] = '\0';
    return buf;
}



int os9_seek(OS9_FILE_D * fp, Sint32 pos)
{
    if ((Sint32)b3toUint32(fp->fsize) < pos) {
    	return -1;
    }
    OF9_FILE_D_setPos(fp, pos);
    return  0;
}



OS9_FILE_D *os9_open_s(Sint32 sct)
{
    OS9_FILE_D *p = calloc(1, sizeof(OS9_FILE_D));

    if (p != NULL) {
    	v_disk_seek(sct << 8);
    	v_disk_read(p, 256);
    	os9_seek(p, 0);
    }
    return p;
}



#define os9_close(fp)	    free(fp)



void os9_init(const char *dname, int offset)
{
    BigEnd24	sctbuf;
    char    	ddbuf[32];
    static char fname[OS9MAXNAME + 3];
    Uint32  	sct;

    v_disk_open(dname, offset);
    v_disk_seek(8);
    v_disk_read(&sctbuf, 3);
    v_disk_seek(31);
    v_disk_read(ddbuf, 32);
    sct = b3toUint32(sctbuf);
    if (o_rootSet)
    	sct = os9rootSct;
    printf("Disk name: %s \t(image size=%#x, os9root-sect=%d)\n", os9_toStr(fname, ddbuf), disk_size, sct);
    os9root = os9_open_s(sct);
}



unsigned os9_read(OS9_FILE_D * fp, Uint8 *buf, unsigned len)
{
    //x Uint16	r, l;
    Uint32  r, l;
    Sint32  fsize = b3toUint32(fp->fsize);
    Sint32  pos   = OF9_FILE_D_getPos( fp );
    Uint32  i	  = (Uint32)-1;
    Sint32  sl	  = 0;

    for (r = len; r > 0; r -= l) {
    	Sint32	ofs, sct;
    	Sint32	s = fsize - pos;
    	if (s <= 0)
    	    return (len - r);
    	//x l = ((Uint32)s < r) ? (Uint16) s : r;
    	l = ((Uint32)s < r) ? (Uint32) s : r;
    	while ((s = sl - pos) <= 0) {
    	    if (i + 1 >= sizeof fp->seglst / sizeof fp->seglst[0])
    	    	return (len - r);
    	    sct = FileSeg_setSS( &fp->seglst[++i] );
    	    sl += (Sint32)sct << 8;
    	}
    	//x l	= ((Uint32)s < l) ? (Uint16) s : l;
    	l   = ((Uint32)s < l) ? (Uint32) s : l;
    	sct =  FileSeg_getLSN( &fp->seglst[i] );
    	sct += FileSeg_setSS( &fp->seglst[i] );
    	ofs = sct << 8;
    	ofs -= s;
    	v_disk_seek( ofs );
    	if (l > 0)
    	    v_disk_read(buf, l);
    	buf += l;
    	pos += l;
    	os9_seek(fp, pos);
    }
    return len;
}


#define os9_term()  	v_disk_close()





// ---------------------------------------------------------------------------
/* tree コマンド */

// tree_sub,get_file中のローカル変数 dirSlot, dirSlotNum を暗黙に参照してるので注意.
/// 次のDirSlotへdを進める.
#define NEXT_DIR(fp, d)     ( ++d < dirSlot + dirSlotNum || ( (d = dirSlot), (g_errN = 0), (dirSlotNum = os9_read( fp, (Uint8 *)dirSlot, 256) / 32), (dirErr += g_errN), (g_errN = 0), dirSlotNum > 0 ))


#define DBUFSIZE    (8*1024)
#define OS9MAXNEST  14


static void report_damage(const char *path)
{
    unsigned i;
    fprintf(stderr, "damaged: %s  error sector [%u sectors: ", path, g_errN);
    for (i = 0; i < g_errN && i < 4; i++)
    	fprintf(stderr, "%s%d", i ? "," : "", (int)g_errFirst[i]);
    fprintf(stderr, "%s]\n", g_errN > 4 ? ",..." : "");
}


/// ファイルを一括生成.
void get_file(OS9_FILE_D * fp, int nest, const char *path)
{
    static char newNm[OS9MAXNAME+3];
    static char hostNm[OS9MAXNAME*3+3];
    OS9_FILE_D *nfp;
    int     	dirSlotNum;
    DirSlot 	dirSlot[8];
    DirSlot 	*d;
    char    	newpath[1024];
    unsigned	n;
    FILE    	*ofp = NULL;
    int     	sz;
    unsigned	dirErr = 0;
    int     	rc;

    // ディレクトリスロットの最初の1セクタを読み込む.
    g_errN = 0;
    sz	       = os9_read(fp, (Uint8 *) dirSlot, 256);
    dirErr = g_errN; g_errN = 0;
    dirSlotNum = sz / 32;
    d	= dirSlot + 1;
    for (;;) {
    	if (NEXT_DIR(fp, d) == 0)
    	    break;

    	// 削除ずみファイルはスキップ.
    	if ((d->fname[0] & (os9KanjiRBF_sw ? 0xff : 0x7f)) <= ' ')
    	    continue;
    	if ((d->fname[0] & 0x7f) == '?')
    	    continue;

    	// ファイル名を取得.
    	os9_toStr(newNm, d->fname);

    	// os9ファイルをオープン.
    	g_errN = 0; g_errLast = (unsigned)-1;
    	nfp = os9_open_s(b3toUint32(d->lsn));

    	sjis_host(newNm, hostNm, sizeof hostNm);
    	strcpy( os9_stpcpy(newpath, path), hostNm);
    	if (nfp->at & B_DIR) {
    	    // ディレクトリの場合.
    	  #ifdef _WIN32     // _MSC_VER
    	    rc = mkdir(newpath);
    	  #else
    	    rc = mkdir(newpath, 0777);
    	  #endif
    	    if (rc) {
    	    	fputs("\n Can't make a directory:", stderr);
    	    	fputs(newpath, stderr);
    	    	exit(2);
    	    	return;
    	    }
    	} else {
    	    // 通常のファイルの場合.
    	    if (access(newpath, 0) == 0) {
    	    	printf("File already exist. Skip : %s\n", newpath);
    	    	continue;
    	    }

    	    ofp = fopen(newpath, "wb");
    	    if (ofp == NULL) {
    	    	fputs("\n Can't open: ", stderr);
    	    	fputs(newpath, stderr);
    	    	exit(2);
    	    	return;
    	    }
    	}

    	if (!o_quiet) printf( "%s\n", newpath );

    	if (nfp->at & B_DIR) {
    	    // ディレクトリの場合は、再帰で処理.
    	    ++n_dirs;
    	    if (nest < OS9MAXNEST) {
    	    	get_file(nfp, nest + 1, strcat(newpath, DIR_SEP_STR));
    	    } else {
    	    	++n_bad;
    	    	fprintf(stderr, "too deep: %s\n", newpath);
    	    }
    	} else {
    	    // 1ファイルの抜き出し.
    	    static Uint8    dbuf[DBUFSIZE];
    	    while ( (n = os9_read(nfp, dbuf, DBUFSIZE)) != 0 ) {
    	    	if (fwrite(dbuf, 1, n, ofp) == 0) {
    	    	    fprintf(stderr, "\n %s : Write error\n", newpath);
    	    	    exit(2);
    	    	}
    	    }
    	    fclose(ofp);
    	    ++n_files;
    	    if (g_errN) {
    	    	++n_bad;
    	    	if (!o_quiet) report_damage(newpath);
    	    	if (o_skipbad) {
    	    	    remove(newpath);
    	    	    fprintf(stderr, "skipped: %s\n", newpath);
    	    	    os9_close(nfp);
    	    	    continue;
    	    	}
    	    }

    	    // 時間を設定.
    	    setFileDate( newpath, 1900+nfp->yy, nfp->mm, nfp->dd, nfp->hh, nfp->min, 0 );
    	}
    	os9_close(nfp);
    }
    if (dirErr) {
    	++n_bad;
    	if (!o_quiet) fprintf(stderr, "damaged: %s (directory error)\n", path);
    }
}




/// ツリー表示の本体.
void tree_sub(OS9_FILE_D * fp, int nest)
{
    OS9_FILE_D *nfp;
    static char tabs[] = "\t\t\t\t\t\t\t\t\t\t\t\t\t\t";
    int     	sct;
    char    	nm[OS9MAXNAME+3];
    char    	hostNm[OS9MAXNAME*3+3];
    int     	dirSlotNum;
    DirSlot 	dirSlot[8];
    DirSlot 	*d;
    int     	sz;
    unsigned	dirErr = 0;

    g_errN = 0;
    sz = os9_read(fp, (Uint8 *) dirSlot, 256);
    dirErr = g_errN; g_errN = 0;
    dirSlotNum = sz / 32;
    d = dirSlot + 1;
    for (;;) {
    	if (NEXT_DIR(fp, d) == 0)
    	    break;
    	os9_toStr(nm, d->fname);
    	if (nm[0] == '\0')
    	    continue;
    	sct = b3toUint32(d->lsn);
    	nfp = os9_open_s(sct);
    	printf("%04d-%02d-%02d %02d:%02d%8d %2d ", 1900+nfp->yy, nfp->mm, nfp->dd, nfp->hh, nfp->min, b3toUint32(nfp->fsize), nfp->sn);
    	sjis_host(nm, hostNm, sizeof hostNm);
    	printf("%s%s\n", &tabs[sizeof(tabs) - nest], hostNm);
    	if (nfp->at & B_DIR) {
    	    if (nest < OS9MAXNEST)
    	    	tree_sub(nfp, nest + 1);
    	    else
    	    	fprintf(stderr, "too deep: %s\n", nm);
    	}
    	os9_close(nfp);
    }
}


/// ツリー表示.
void tree(void)
{
    tree_sub(os9root, 1);
}





// ---------------------------------------------------------------------------

void help(void)
{
  #ifdef JAPANESE
    fputs("os9img2file v0.61  os9 FDDベタイメージからファイルを取得.  " __DATE__ "\n"
    	  "                                                     modified by tenk*\n"
    	  "     元プログラム   getos9 v0.3  OS9->MS-DOS file converter for PC9801\n"
    	  "                            Copyright (c) 1989,1990,1992 by k.murakami\n"
    	  "                                          (modified for PC-AT by Gigo)\n"
    	  "\n"
    	  "Usage> os9img2file tree [option] diskimage\n"
    	  "       os9img2file get  [option] [get-option] diskimage\n"
    	  "  option:      -o#     LSN 0 の位置 (256バイトのセクタ数)\n"
    	  "                       (既定は LSN 0 の内容から探す)\n"
    	  "               -k[-]   漢字RBF ディスク対策 -k- off\n"
    	  "               -r#     LSN # のディレクトリをルートにする\n"
    	  "               -iIMI   イメージ情報ファイル(.imi)の読込\n"
    	  "                       ([volume] offset。get は [imh] file、sector_bytes も)\n"
    	  "  get-option:  -dDIR   出力ディレクトリ\n"
    	  "               -D      イメージ名 (拡張子なし) のディレクトリを作って出力\n"
    	  "                       (-d の DIR の中、無ければ現在の場所)\n"
    	  "               -eIMH   エラーセクタ情報ファイル(.imh)の読込\n"
    	  "               -s      エラーセクタを含むファイルは出力しない\n"
    	  "               -q      メッセージを減らす\n"
    	  "  diskimage: 生 / D88 / D77 / zip (イメージ + .imh + .imi)。\n"
    	  "             同じ場所の IMAGE.imh、IMAGE.imi も読む\n"
    	  , stderr);
  #else
    fputs("os9img2file v0.61  os9 FDD Image -> file converter.  " __DATE__ "\n"
    	  "                                               modified by tenk*\n"
    	  "   [original] getos9 v0.3  OS9->MS-DOS file converter for PC9801\n"
    	  "                      Copyright (c) 1989,1990,1992 by k.murakami\n"
    	  "                                    (modified for PC-AT by Gigo)\n"
    	  "\n"
    	  "Usage> os9img2file tree [option] diskimage\n"
    	  "       os9img2file get  [option] [get-option] diskimage\n"
    	  "  option:      -o#     LSN 0 position in 256-byte sectors\n"
    	  "                       (default: found from LSN 0)\n"
    	  "               -k[-]   for Kanji RBF   -k- off\n"
    	  "               -r#     use the directory at LSN # as the root\n"
    	  "               -iIMI   use .imi-file (image info, from dskimg_r)\n"
    	  "                       ([volume] offset; for get also [imh] file and\n"
    	  "                       sector_bytes)\n"
    	  "  get-option:  -dDIR   output directory\n"
    	  "               -D      write into a directory named after the image\n"
    	  "                       (IMAGE.d77 -> IMAGE; in DIR of -d, or the current one)\n"
    	  "               -eIMH   use .imh-file (sector-error-info.)\n"
    	  "               -s      skip files that have error sectors\n"
    	  "               -q      quiet\n"
    	  "  diskimage: raw / D88 / D77 / zip (image + .imh + .imi).\n"
    	  "             IMAGE.imh and IMAGE.imi next to the image are read too.\n"
    	  , stderr);
  #endif
    exit(1);
}



/* IMAGE.imi / IMAGE.imh next to the image when they are not given */
static int exists_file(const char *f) { FILE *fp = fopen(f, "rb"); if (fp) fclose(fp); return fp != NULL; }
static void swap_ext(const char *img, const char *ext, char *out)
{
    const char *dot = strrchr(img, '.'), *sl = strrchr(img, '/'), *bs = strrchr(img, '\\');
    size_t n;
    if (bs > sl) sl = bs;
    n = (dot && (!sl || dot > sl)) ? (size_t)(dot - img) : strlen(img);
    memcpy(out, img, n); strcpy(out + n, ext);
}
static void imi_relative(const char *imi, const char *rel, char *out)
{
    const char *sl = strrchr(imi, '/'), *bs = strrchr(imi, '\\');
    size_t n = 0;
    if (bs > sl) sl = bs;
    if (rel[0] != '/' && rel[0] != '\\' && !(rel[0] && rel[1] == ':') && sl)
    	n = (size_t)(sl - imi) + 1;
    memcpy(out, imi, n); strcpy(out + n, rel);
}
static void v_disk_open_early(const char *img, const char *imi, const char *imh)
{
    char buf[1100], ibuf[1100], rel[256];
    v_disk_prepare(img);
    if (imi == NULL) { swap_ext(img, ".imi", ibuf); if (exists_file(ibuf)) imi = ibuf; }
    if (imi) v_disk_readImi(imi);
    if (imh == NULL && imi) {
    	imi_str("imh", "file", rel, sizeof rel);
    	if (rel[0]) { imi_relative(imi, rel, buf); if (exists_file(buf)) imh = buf; }
    }
    if (imh == NULL) { swap_ext(img, ".imh", buf); if (exists_file(buf)) imh = buf; }
    v_disk_readErrSectInfo(imh);
}

static void make_dir(const char *path)
{
  #ifdef _WIN32 // _MSC_VER
    mkdir(path);
  #else
    mkdir(path, 0777);
  #endif
}

#define DefaultOffset	    (-1)


int main(int argc, char *argv[])
{
    int     	i;
    int     	offset	      = DefaultOffset;
    const char	*dstDir       = "";
    const char	*cmd	      = NULL;
    const char	*img	      = NULL;
    const char	*errSectFName = NULL;
    const char	*imiFName     = NULL;
    const char	*getOnly      = NULL;
    int     	imgDir	      = 0;

    for (i = 1; i < argc; i++) {
    	const char  *p = argv[i];
    	if (p[0] == '-') {
    	    if (p[1] == 'o')	    // -o
    	    	offset = strtol(p+2,0,0);
    	    else if (p[1] == 'k')   // -k
    	    	os9KanjiRBF_sw = (p[2] != '-');
    	    else if (p[1] == 'r')   // -r
    	    	os9rootSct = strtol(p+2,0,0), o_rootSet = 1;
    	    else if (p[1] == 'd')   // -d
    	    	dstDir = p+2, getOnly = p;
    	    else if (p[1] == 'e')   // -e
    	    	errSectFName = p+2, getOnly = p;
    	    else if (p[1] == 'i')   // -i
    	    	imiFName = p+2;
    	    else if (p[1] == 's')   // -s
    	    	o_skipbad = 1, getOnly = p;
    	    else if (p[1] == 'D')   // -D
    	    	imgDir = 1, getOnly = p;
    	    else if (p[1] == 'q')   // -q
    	    	o_quiet = 1, getOnly = p;
    	    else
    	    	help();
    	} else {
    	    if (cmd == NULL)
    	    	cmd = p;
    	    else if (img == NULL)
    	    	img = p;
    	    else
    	    	help();
    	}
    }

    if (cmd == NULL || img == NULL)
    	help();
    if (getOnly && strcmp(cmd, "get") != 0) {
    	fprintf(stderr, "%s: only for get\n", getOnly);
    	return 1;
    }

    v_disk_open_early(img, imiFName, errSectFName);
    os9_init(img, offset);

    if (strcmp(cmd, "tree") == 0) {
    	// ファイルをツリー表示.
    	tree();

    } else if (strcmp(cmd, "get") == 0) {
    	// 生成先ディレクトリの準備.
    	char newpath[ 1024 ];
    	char *d = os9_stpcpy( newpath, dstDir );
    	if (d > newpath && d[-1] != DIR_SEP_STR[0])
    	    strcpy((char*)d, DIR_SEP_STR);
    	if (newpath[0])
    	    make_dir(newpath);
    	if (imgDir) {
    	    // イメージ名 (拡張子なし) のディレクトリを作る.
    	    const char *b = img, *q, *e;
    	    for (q = img; *q; q++) {
    	    	if (*q == '/' || *q == '\\' || *q == ':')
    	    	    b = q + 1;
    	    }
    	    e = strrchr(b, '.');
    	    if (e == NULL || e == b) {
    	    	fprintf(stderr, "-D: the image name has no extension: %s\n", b);
    	    	return 1;
    	    }
    	    d = newpath + strlen(newpath);
    	    memcpy(d, b, e - b);
    	    strcpy(d + (e - b), DIR_SEP_STR);
    	    make_dir(newpath);
    	}

    	// ファイルを一括生成.
    	get_file(os9root, 1, newpath);
    	if (!o_quiet || n_bad)
    	    fprintf(stderr, "%u files, %u directories, %u damaged\n", n_files, n_dirs, n_bad);

    } else {
    	help();
    }

    os9_term();
    return n_bad ? 2 : 0;
}
