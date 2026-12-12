/* tkk.c: tkk, the tiny kana-kanji engine (reference for the 6809 tkk.asm) */
#include <string.h>
#include "tkk.h"

static unsigned char const* tkd_sec(TkDic const* d, long n)
{
    return d->img + n * TKD_SEC;
}

int tkd_open(TkDic* d, unsigned char const* img, long size)
{
    d->img = img;
    d->size = size;
    if (size < TKD_SEC || memcmp(img, "TKK1", 4) != 0)
        return -1;
    d->nblk = (img[TH_NBLK] << 8) | img[TH_NBLK + 1];
    d->nidx = (img[TH_NIDX] << 8) | img[TH_NIDX + 1];
    if (d->nblk == 0 || d->nidx > TKD_MAXIDX || (long)(1 + d->nidx + d->nblk) * TKD_SEC > size)
        return -1;
    return 0;
}

static int key4cmp(unsigned char const* k, unsigned char const* r, int n)
{
    int i;
    for (i = 0; i < TKD_KEY; ++i) {
        int b = i < n ? r[i] : 0;
        if (k[i] != b)
            return k[i] - b;
    }
    return 0;
}

static int ycmp(unsigned char const* a, int na, unsigned char const* b, int nb)
{
    int n = na < nb ? na : nb;
    int c = memcmp(a, b, (size_t)n);
    if (c)
        return c;
    return na - nb;
}

static int last_le(unsigned char const* keys, int cnt, unsigned char const* r, int n)
{
    int i = 0;
    while (i + 1 < cnt && key4cmp(keys + (i + 1) * TKD_KEY, r, n) <= 0)
        ++i;
    return i;
}

static int blk_for(TkDic const* d, unsigned char const* r, int n)
{
    int t = last_le(d->img + TH_TOP, d->nidx, r, n);
    int c = d->nblk - t * TKD_NKEY;
    int i = t * TKD_NKEY + last_le(tkd_sec(d, 1 + t), c < TKD_NKEY ? c : TKD_NKEY, r, n);
    while (i > 0) {
        unsigned char const* b = tkd_sec(d, 1 + d->nidx + i);
        if (ycmp(b + 1, b[0] & 15, r, n) <= 0)
            break;
        --i;
    }
    return i;
}

static unsigned char const* rec_next(unsigned char const* p, unsigned char* cur, int* ncur)
{
    int pre = p[0] >> 4;
    int suf = p[0] & 15;
    memcpy(cur + pre, p + 1, (size_t)suf);
    *ncur = pre + suf;
    return p + 1 + suf;
}

static unsigned char const* cand_skip(unsigned char const* p)
{
    int cnt = *p++;
    while (cnt-- > 0)
        p += 1 + *p;
    return p;
}

unsigned char const* tkd_find(TkDic const* d, unsigned char const* r, int n, int* nc)
{
    unsigned char const* p = tkd_sec(d, 1 + d->nidx + blk_for(d, r, n));
    unsigned char cur[16];
    int m;
    while (*p) {
        int c;
        p = rec_next(p, cur, &m);
        c = ycmp(cur, m, r, n);
        if (c == 0) {
            *nc = *p;
            return p + 1;
        }
        if (c > 0)
            break;
        p = cand_skip(p);
    }
    return 0;
}

int tkd_longest(TkDic const* d, unsigned char const* r, int n)
{
    int best = 0;
    while (n > best) {
        int i = blk_for(d, r, n);
        unsigned char const* b = tkd_sec(d, 1 + d->nidx + i);
        unsigned char const* p = b;
        unsigned char cur[16];
        int m;
        int c = 0;
        while (*p) {
            p = rec_next(p, cur, &m);
            if (ycmp(cur, m, r, n) > 0)
                break;
            if (m > best && memcmp(cur, r, (size_t)m) == 0)
                best = m;
            p = cand_skip(p);
        }
        m = b[0] & 15;
        while (c < m && c < n && b[1 + c] == r[c])
            ++c;
        if (i == 0)
            break;
        n = c == m ? c - 1 : c;
    }
    return best;
}

#define TT_ROW      0x10
#define TT_GLIDE    0x20

unsigned char g_tktab[TK_TAB];
int g_tk_n;
int g_tk_set;
int g_tk_hk;
int g_tk_hkp;
int g_tk_fw;

static struct { char const* key; int type; char const* def; } const s_rdef[] = {
    { "a", 'L', "a" }, { "i", 'L', "i" }, { "u", 'L', "u" }, { "e", 'L', "e" }, { "o", 'L', "o" },
    { "k", 'R', "ka ki ku ke ko" }, { "g", 'R', "ga gi gu ge go" },
    { "s", 'R', "sa si su se so" }, { "z", 'R', "za zi zu ze zo" },
    { "t", 'R', "ta ti tu te to" }, { "d", 'R', "da di du de do" },
    { "n", 'R', "na ni nu ne no" }, { "h", 'R', "ha hi hu he ho" },
    { "b", 'R', "ba bi bu be bo" }, { "p", 'R', "pa pi pu pe po" },
    { "m", 'R', "ma mi mu me mo" }, { "y", 'R', "ya i yu _ yo" },
    { "r", 'R', "ra ri ru re ro" }, { "w", 'R', "wa _ u _ wo" },
    { "c", 'R', "ka si ku se ko" },
    { "x", 'R', "xa xi xu xe xo" }, { "l", 'R', "xa xi xu xe xo" },
    { "xy", 'R', "xya _ xyu _ xyo" }, { "ly", 'R', "xya _ xyu _ xyo" },
    { "ky", 'A', "ki" }, { "gy", 'A', "gi" }, { "sy", 'A', "si" }, { "zy", 'A', "zi" },
    { "jy", 'A', "zi" }, { "ty", 'A', "ti" }, { "cy", 'A', "ti" }, { "dy", 'A', "di" },
    { "ny", 'A', "ni" }, { "hy", 'A', "hi" }, { "by", 'A', "bi" }, { "py", 'A', "pi" },
    { "my", 'A', "mi" }, { "ry", 'A', "ri" }, { "th", 'A', "te" }, { "dh", 'A', "de" },
    { "sh", 'J', "si" }, { "ch", 'J', "ti" }, { "j", 'J', "zi" },
    { "f", 'B', "hu" }, { "v", 'B', "vu" }, { "q", 'B', "ku" }, { "ts", 'B', "tu" },
    { "nn", 'L', "nn" }, { "n'", 'L', "nn" }, { "xn", 'L', "nn" },
    { "xtu", 'L', "xtu" }, { "xtsu", 'L', "xtu" }, { "ltu", 'L', "xtu" }, { "ltsu", 'L', "xtu" },
    { "xwa", 'L', "xwa" }, { "lwa", 'L', "xwa" },
    { "-", 'L', "-" }, { ",", 'L', "@8141" }, { ".", 'L', "@8142" },
    { "[", 'L', "@8175" }, { "]", 'L', "@8176" }, { "/", 'L', "@8145" },
    { 0, 0, 0 }
};

static char const* const s_setdef[3] = {
    "xya xi xyu xe xyo", "xya _ xyu xe xyo", "xa xi _ xe xo"
};

static int def5(char const* d, unsigned char* out)
{
    char b[8];
    int i;
    for (i = 0; i < 5; ++i) {
        int n = 0;
        while (*d == ' ')
            ++d;
        while (*d && *d != ' ' && n < 7)
            b[n++] = *d++;
        b[n] = 0;
        if (strcmp(b, "_") == 0)
            out[i] = 0;
        else if (kk_def_parse(b, out + i, 1) != 1)
            return -1;
    }
    return 0;
}

int tkk_tab_init(void)
{
    int n = 0;
    int i;
    if (kk_tab_init() < 0)
        return -1;
    for (i = 0; s_rdef[i].key; ++i) {
        char const* k = s_rdef[i].key;
        int kl = (int)strlen(k);
        unsigned char b[8];
        int r;
        memcpy(g_tktab + n, k, (size_t)kl);
        g_tktab[n + kl - 1] |= 0x80;
        n += kl;
        switch (s_rdef[i].type) {
        case 'L':
            r = kk_def_parse(s_rdef[i].def, b, 3);
            if (r <= 0)
                return -1;
            g_tktab[n++] = (unsigned char)r;
            memcpy(g_tktab + n, b, (size_t)r);
            n += r;
            break;
        case 'R':
            g_tktab[n++] = TT_ROW;
            if (def5(s_rdef[i].def, g_tktab + n) < 0)
                return -1;
            n += 5;
            break;
        default:
            g_tktab[n++] = (unsigned char)(TT_GLIDE + (s_rdef[i].type == 'A' ? 0 : s_rdef[i].type == 'J' ? 5 : 10));
            if (kk_def_parse(s_rdef[i].def, g_tktab + n, 1) != 1)
                return -1;
            ++n;
            break;
        }
    }
    g_tktab[n++] = 0;
    g_tk_set = n;
    for (i = 0; i < 3; ++i) {
        if (def5(s_setdef[i], g_tktab + n) < 0)
            return -1;
        n += 5;
    }
    g_tk_hk = n;
    for (i = 0; i < 0x3D; ++i)
        g_tktab[n++] = (unsigned char)(i < 5 ? 0 : g_hk[i].b[0]);
    g_tk_hkp = n;
    for (i = 0; i < 5; ++i)
        g_tktab[n++] = g_hk[i].b[1];
    g_tk_fw = n;
    for (i = 0; i < 95; ++i)
        g_tktab[n++] = (unsigned char)g_fwascii[i];
    g_tk_n = n;
    return 0;
}

static int is_kana(int b)
{
    return b >= 1 && b <= K_LAST;
}

static int vowel(int c)
{
    char const* v = "aiueo";
    char const* p = c ? strchr(v, c) : 0;
    return p ? (int)(p - v) : -1;
}

static int roma_look(unsigned char const* s, int n, unsigned char* out, int* no, int* pfx)
{
    unsigned char const* p = g_tktab;
    *pfx = 0;
    while (*p) {
        unsigned char const* k = p;
        int kl = 0;
        int t;
        int sz;
        int m;
        while (!(p[kl] & 0x80))
            ++kl;
        ++kl;
        p += kl;
        t = *p++;
        sz = t < TT_ROW ? t : t == TT_ROW ? 5 : 1;
        m = 1;
        if (n <= kl) {
            int i;
            for (i = 0; i < n; ++i) {
                if (s[i] != (k[i] & 0x7F))
                    m = 0;
            }
            if (m) {
                if (n == kl && t < TT_ROW) {
                    memcpy(out, p, (size_t)t);
                    *no = t;
                    return 1;
                }
                *pfx = 1;
            }
        } else if (n == kl + 1 && t >= TT_ROW) {
            int i;
            int v = vowel(s[kl]);
            for (i = 0; i < kl; ++i) {
                if (s[i] != (k[i] & 0x7F))
                    m = 0;
            }
            if (m && v >= 0) {
                if (t == TT_ROW) {
                    if (p[v]) {
                        out[0] = p[v];
                        *no = 1;
                        return 1;
                    }
                } else {
                    int x = g_tktab[g_tk_set + (t - TT_GLIDE) + v];
                    out[0] = p[0];
                    *no = 1;
                    if (x)
                        out[(*no)++] = (unsigned char)x;
                    return 1;
                }
            }
        }
        p += sz;
    }
    return 0;
}

static void y_put(TkEng* e, unsigned char const* b, int n)
{
    if (e->ny + n <= TK_MAXY) {
        memcpy(e->y + e->ny, b, (size_t)n);
        e->ny += n;
    }
}

static void y_putk(TkEng* e, int k)
{
    unsigned char b = (unsigned char)k;
    y_put(e, &b, 1);
}

static void y_put2(TkEng* e, int hi, int lo)
{
    unsigned char b[2];
    b[0] = (unsigned char)hi;
    b[1] = (unsigned char)lo;
    y_put(e, b, 2);
}

static void y_putfw(TkEng* e, int c)
{
    int hi = 0x81;
    if ((c >= '0' && c <= '9') || ((c & 0xDF) >= 'A' && (c & 0xDF) <= 'Z'))
        hi = 0x82;
    y_put2(e, hi, g_tktab[g_tk_fw + c - 0x20]);
}

static void roma_shift(TkEng* e)
{
    --e->nroma;
    memmove(e->roma, e->roma + 1, (size_t)e->nroma);
}

static void roma_feed(TkEng* e, int c)
{
    if (e->nroma >= 4) {
        y_putfw(e, e->roma[0]);
        roma_shift(e);
    }
    e->roma[e->nroma++] = (unsigned char)c;
    while (e->nroma > 0) {
        unsigned char o[4];
        int no;
        int pfx;
        int c0 = e->roma[0];
        if (roma_look(e->roma, e->nroma, o, &no, &pfx)) {
            y_put(e, o, no);
            e->nroma = 0;
            return;
        }
        if (pfx)
            return;
        if (e->nroma >= 2 && c0 == e->roma[1] && c0 >= 'b' && c0 <= 'z' && vowel(c0) < 0 && c0 != 'n')
            y_putk(e, K_XTU);
        else if (c0 == 'n' && e->nroma >= 2)
            y_putk(e, K_N);
        else
            y_putfw(e, c0);
        roma_shift(e);
    }
}

static void roma_flush(TkEng* e)
{
    while (e->nroma > 0) {
        if (e->roma[0] == 'n')
            y_putk(e, K_N);
        else
            y_putfw(e, e->roma[0]);
        roma_shift(e);
    }
}

static void ch_feed(TkEng* e, int c)
{
    if (!e->alpha && c >= 'A' && c <= 'Z') {
        roma_flush(e);
        e->alpha = 1;
    }
    if (e->alpha)
        y_putfw(e, c);
    else
        roma_feed(e, c);
}

static void hk_feed(TkEng* e, int c)
{
    if (c == 0xDE || c == 0xDF) {
        int v = 0;
        if (e->ny > 0 && is_kana(e->y[e->ny - 1]))
            v = kk_voice(e->y[e->ny - 1], c == 0xDE ? 1 : 2);
        if (v)
            e->y[e->ny - 1] = (unsigned char)v;
        else
            y_put2(e, 0x81, c == 0xDE ? 0x4A : 0x4B);
        return;
    }
    if (g_tktab[g_tk_hk + c - 0xA1])
        y_putk(e, g_tktab[g_tk_hk + c - 0xA1]);
    else
        y_put2(e, 0x81, g_tktab[g_tk_hkp + c - 0xA1]);
}

static int text_out(unsigned char const* t, int n, unsigned char* out, int max)
{
    int i = 0;
    int o = 0;
    int kc = 0;
    while (i < n) {
        int b = t[i];
        unsigned int c;
        if (b == KT_KATA && i + 1 < n) {
            kc = t[i + 1];
            i += 2;
            continue;
        }
        if (is_kana(b)) {
            if (b == K_CHO)
                c = 0x815B;
            else if (b == K_VU)
                c = 0x8394;
            else if (kc > 0)
                c = 0x8300 + b + 0x3F + (b + 0x3F >= 0x7F ? 1 : 0);
            else
                c = 0x829E + b;
            ++i;
            if (kc > 0)
                --kc;
        } else {
            if (i + 1 >= n)
                break;
            c = ((unsigned int)b << 8) | t[i + 1];
            i += 2;
        }
        if (o + 2 > max)
            break;
        out[o++] = (unsigned char)(c >> 8);
        out[o++] = (unsigned char)c;
    }
    return o;
}

static void out_put(TkEng* e, unsigned char const* t, int n)
{
    e->nout += text_out(t, n, e->out + e->nout, TK_OUT - e->nout);
}

static int run_len(TkEng const* e, int st)
{
    int p = st;
    if (is_kana(e->y[st])) {
        while (p < e->ny && is_kana(e->y[p]))
            ++p;
    } else {
        while (p < e->ny && !is_kana(e->y[p]))
            p += 2;
    }
    return p - st;
}

static int cand_add(TkEng* e, unsigned char const* t, int n, int lim)
{
    int i;
    int p = 0;
    for (i = 0; i < e->nc; ++i) {
        int m = e->cb[p];
        if (m == n && memcmp(e->cb + p + 1, t, (size_t)n) == 0)
            return i;
        p += 1 + m;
    }
    if (e->ncb + 1 + n > lim)
        return -1;
    e->cb[e->ncb] = (unsigned char)n;
    memcpy(e->cb + e->ncb + 1, t, (size_t)n);
    e->ncb += 1 + n;
    return e->nc++;
}

static int rec_size(unsigned char const* r)
{
    return 2 + r[0] + r[1 + r[0]];
}

static void learn_add(TkEng* e, unsigned char const* t, int nt)
{
    int sz = 2 + e->len + nt;
    int p = 0;
    while (p < e->nlrn) {
        unsigned char* r = e->lrn + p;
        int rs = rec_size(r);
        if (r[0] == e->len && memcmp(r + 1, e->y, (size_t)e->len) == 0
                && r[1 + r[0]] == nt && memcmp(r + 2 + r[0], t, (size_t)nt) == 0) {
            memmove(r, r + rs, (size_t)(e->nlrn - p - rs));
            e->nlrn -= rs;
            break;
        }
        p += rs;
    }
    p = 0;
    while (p < e->nlrn && p + rec_size(e->lrn + p) + sz <= TK_LRN)
        p += rec_size(e->lrn + p);
    e->nlrn = p;
    memmove(e->lrn + sz, e->lrn, (size_t)e->nlrn);
    e->lrn[0] = (unsigned char)e->len;
    memcpy(e->lrn + 1, e->y, (size_t)e->len);
    e->lrn[1 + e->len] = (unsigned char)nt;
    memcpy(e->lrn + 2 + e->len, t, (size_t)nt);
    e->nlrn += sz;
}

static void build(TkEng* e)
{
    unsigned char k[TK_MAXY + 2];
    e->nc = 0;
    e->ncb = 0;
    e->sel = 0;
    if (is_kana(e->y[0])) {
        int cnt = 0;
        unsigned char const* p = 0;
        int lim = TK_CB - 2 * e->len - 5;
        int i;
        int q = 0;
        int full = 0;
        if (e->len <= TK_DMAX)
            p = tkd_find(&e->dic, e->y, e->len, &cnt);
        while (q < e->nlrn && !full) {
            unsigned char const* r = e->lrn + q;
            q += rec_size(r);
            if (r[0] == e->len && memcmp(r + 1, e->y, (size_t)e->len) == 0)
                full = cand_add(e, r + 2 + r[0], r[1 + r[0]], lim) < 0;
        }
        for (i = 0; p && !full && i < cnt; ++i) {
            int len = *p++;
            if (len == 0) {
                if (cand_add(e, e->y, e->len, lim) < 0)
                    break;
            } else if (cand_add(e, p, len, lim) < 0) {
                break;
            }
            p += len;
        }
        e->ih = cand_add(e, e->y, e->len, TK_CB);
        k[0] = KT_KATA;
        k[1] = (unsigned char)e->len;
        memcpy(k + 2, e->y, (size_t)e->len);
        e->ik = cand_add(e, k, e->len + 2, TK_CB);
    } else {
        e->ih = cand_add(e, e->y, e->len, TK_CB);
        e->ik = e->ih;
    }
}

static void conv_start(TkEng* e, int key)
{
    int r = run_len(e, 0);
    e->conv = 1;
    e->len = r;
    if (key == 0x20 && is_kana(e->y[0])) {
        int L = tkd_longest(&e->dic, e->y, r < TK_DMAX ? r : TK_DMAX);
        if (L > 0)
            e->len = L;
    }
    build(e);
    if (key == KK_F6)
        e->sel = e->ih;
    else if (key == KK_F7)
        e->sel = e->ik;
}

static unsigned char const* cand_ptr(TkEng const* e, int i)
{
    unsigned char const* p = e->cb;
    while (i-- > 0)
        p += 1 + *p;
    return p;
}

static void commit_seg(TkEng* e)
{
    unsigned char const* c = cand_ptr(e, e->sel);
    if (e->sel > 0 && is_kana(e->y[0]) && e->len <= TK_DMAX)
        learn_add(e, c + 1, *c);
    out_put(e, c + 1, *c);
    e->ny -= e->len;
    memmove(e->y, e->y + e->len, (size_t)e->ny);
    e->conv = 0;
}

static void clear(TkEng* e)
{
    e->nroma = 0;
    e->ny = 0;
    e->conv = 0;
}

void tkk_init(TkEng* e)
{
    TkDic d = e->dic;
    memset(e, 0, sizeof *e);
    e->dic = d;
}

int tkk_busy(TkEng const* e)
{
    return e->ny > 0 || e->nroma > 0;
}

static void y_bs(TkEng* e)
{
    int i = 0;
    int last = 0;
    while (i < e->ny) {
        last = i;
        i += is_kana(e->y[i]) ? 1 : 2;
    }
    e->ny = last;
}

static int key_input(TkEng* e, int key)
{
    if (!tkk_busy(e)) {
        e->alpha = 0;
        if (key >= 0x21 && key <= 0x7E) {
            ch_feed(e, key);
            return 1;
        }
        if (key >= 0xA1 && key <= 0xDF) {
            hk_feed(e, key);
            return 1;
        }
        return 0;
    }
    if (key >= 0x21 && key <= 0x7E) {
        ch_feed(e, key);
        return 1;
    }
    if (key >= 0xA1 && key <= 0xDF) {
        roma_flush(e);
        hk_feed(e, key);
        return 1;
    }
    switch (key) {
    case 0x20:
    case KK_F6:
    case KK_F7:
        roma_flush(e);
        if (e->ny > 0)
            conv_start(e, key);
        return 1;
    case KK_ENTER:
        roma_flush(e);
        out_put(e, e->y, e->ny);
        clear(e);
        return 1;
    case KK_BS:
        if (e->nroma > 0)
            --e->nroma;
        else
            y_bs(e);
        return 1;
    case KK_ESC:
        clear(e);
        return 1;
    default:
        return 1;
    }
}

int tkk_key(TkEng* e, int key)
{
    if (!e->conv)
        return key_input(e, key);
    if ((key >= 0x21 && key <= 0x7E) || (key >= 0xA1 && key <= 0xDF)) {
        commit_seg(e);
        return key_input(e, key);
    }
    switch (key) {
    case 0x20:
    case KK_DOWN:
        if (++e->sel >= e->nc)
            e->sel = 0;
        return 1;
    case KK_UP:
        if (e->sel == 0)
            e->sel = e->nc;
        --e->sel;
        return 1;
    case KK_LEFT:
        if (is_kana(e->y[0]) && e->len > 1) {
            --e->len;
            build(e);
        }
        return 1;
    case KK_RIGHT:
        if (is_kana(e->y[0]) && e->len < run_len(e, 0)) {
            ++e->len;
            build(e);
        }
        return 1;
    case KK_ENTER:
        commit_seg(e);
        return 1;
    case KK_BS:
    case KK_ESC:
        e->conv = 0;
        return 1;
    case KK_F6:
        e->sel = e->ih;
        return 1;
    case KK_F7:
        e->sel = e->ik;
        return 1;
    default:
        return 1;
    }
}

int tkk_disp(TkEng const* e, unsigned char* txt, unsigned char* attr, int max, int* cur)
{
    int n = 0;
    int i;
    if (!e->conv) {
        n = text_out(e->y, e->ny, txt, max);
        for (i = 0; i < e->nroma && n < max; ++i)
            txt[n++] = e->roma[i];
        memset(attr, 0, (size_t)n);
        *cur = n;
        return n;
    }
    {
        unsigned char const* c = cand_ptr(e, e->sel);
        n = text_out(c + 1, *c, txt, max);
        memset(attr, 2, (size_t)n);
        *cur = 0;
        i = text_out(e->y + e->len, e->ny - e->len, txt + n, max - n);
        memset(attr + n, 0, (size_t)i);
        n += i;
    }
    return n;
}
