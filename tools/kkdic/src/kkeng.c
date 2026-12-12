/* kkeng.c: kkfep conversion engine (reference for the 8088 / 6809 versions) */
#include <string.h>
#include "kkeng.h"

#define C_SEG       16
#define C_FUZ       12
#define C_ONE       8
#define C_CONJ      1
#define C_HIRA      1

#define RM_NOUN     0
#define RM_CONJ     1
#define RM_ONBIN    2
#define C_BUILTIN   2
#define C_FUZONLY   24
#define C_UNK       48
#define C_INF       0xFFFF

static unsigned short s_ccost[KE_MAXC];

static unsigned int rd16(unsigned char const* p)
{
    return (unsigned int)p[0] | ((unsigned int)p[1] << 8);
}

static int ycmp(unsigned char const* a, int na, unsigned char const* b, int nb)
{
    int n = na < nb ? na : nb;
    int c = memcmp(a, b, (size_t)n);
    if (c)
        return c;
    return na - nb;
}

static int is_kana(int b)
{
    return b >= 1 && b <= K_LAST;
}

int kkd_open(KkDic* d, unsigned char const* img, long size)
{
    if (size < KKD_HDR || memcmp(img + KH_MAGIC, "KKD1", 4) != 0)
        return -1;
    if (img[KH_VER] != KKD_VER || img[KH_KEYLEN] != KKD_KEY || img[KH_BLKSHIFT] != 10)
        return -1;
    d->img = img;
    d->size = size;
    d->nblk = (int)rd16(img + KH_NBLK);
    d->data = (long)rd16(img + KH_DATAOFF) * 256;
    if (d->data + (long)d->nblk * KKD_BLK > size)
        return -1;
    return 0;
}

static int kcmp(unsigned char const* key, unsigned char const* r, int n)
{
    int i;
    for (i = 0; i < KKD_KEY; ++i) {
        int c = i < n ? r[i] : 0;
        if (key[i] != c)
            return (int)key[i] - c;
    }
    return 0;
}

unsigned char const* kkd_find(KkDic const* d, unsigned char const* r, int n, int* nc)
{
    unsigned char const* idx = d->img + KKD_HDR;
    int lo = 0;
    int hi = d->nblk;
    int a;
    int b;
    int k;
    while (lo < hi) {
        int m = (lo + hi) / 2;
        if (kcmp(idx + m * KKD_KEY, r, n) < 0)
            lo = m + 1;
        else
            hi = m;
    }
    a = lo;
    hi = d->nblk;
    while (lo < hi) {
        int m = (lo + hi) / 2;
        if (kcmp(idx + m * KKD_KEY, r, n) <= 0)
            lo = m + 1;
        else
            hi = m;
    }
    b = lo;
    for (k = a > 0 ? a - 1 : 0; k < b; ++k) {
        unsigned char const* blk = d->img + d->data + (long)k * KKD_BLK;
        unsigned char cur[16];
        int pos = 0;
        while (pos < KKD_BLK && blk[pos]) {
            int pre = blk[pos] >> 4;
            int suf = blk[pos] & 15;
            int c;
            int cnt;
            int i;
            memcpy(cur + pre, blk + pos + 1, (size_t)suf);
            pos += 1 + suf;
            c = ycmp(cur, pre + suf, r, n);
            if (c == 0) {
                *nc = blk[pos];
                return blk + pos + 1;
            }
            if (c > 0)
                return 0;
            cnt = blk[pos++];
            for (i = 0; i < cnt; ++i) {
                int h = blk[pos++];
                int len = h & 15;
                if (len == 0)
                    len = blk[pos++];
                if (h & 0x80)
                    ++pos;
                pos += len;
            }
        }
    }
    return 0;
}

int kke_text_out(unsigned char const* t, int n, unsigned char* out, int max)
{
    int i = 0;
    int o = 0;
    while (i < n) {
        int b = t[i];
        if (b == KT_RAW && i + 1 < n) {
            int c = t[i + 1];
            if (o + c > max)
                return -1;
            memcpy(out + o, t + i + 2, (size_t)c);
            o += c;
            i += 2 + c;
        } else if (b == KT_KATA && i + 1 < n) {
            int c = t[i + 1];
            int r = kk_text_kata(t + i + 2, c, out + o, max - o);
            if (r < 0)
                return -1;
            o += r;
            i += 2 + c;
        } else if (is_kana(b)) {
            int r = kk_text_sjis(t + i, 1, out + o, max - o);
            if (r < 0)
                return -1;
            o += r;
            ++i;
        } else {
            if (o + 2 > max || i + 1 >= n)
                return -1;
            out[o++] = t[i];
            out[o++] = t[i + 1];
            i += 2;
        }
    }
    return o;
}

static void y_put(KkEng* e, unsigned char const* b, int n)
{
    if (e->ny + n <= KE_MAXY) {
        memcpy(e->y + e->ny, b, (size_t)n);
        e->ny += n;
    }
}

static void y_putk(KkEng* e, int k)
{
    unsigned char b = (unsigned char)k;
    y_put(e, &b, 1);
}

static void y_putfw(KkEng* e, int c)
{
    unsigned char b[2];
    unsigned int v = g_fwascii[c - 0x20];
    b[0] = (unsigned char)(v >> 8);
    b[1] = (unsigned char)v;
    y_put(e, b, 2);
}

static int roma_look(char const* s, int n, int* pfx)
{
    int i;
    int ex = -1;
    *pfx = 0;
    for (i = 0; i < g_nroma; ++i) {
        char const* k = g_roma[i].key;
        if (strncmp(k, s, (size_t)n) == 0) {
            if (k[n] == 0)
                ex = i;
            else
                *pfx = 1;
        }
    }
    return ex;
}

static void roma_shift(KkEng* e)
{
    --e->nroma;
    memmove(e->roma, e->roma + 1, (size_t)e->nroma);
}

static void roma_feed(KkEng* e, int c)
{
    if (e->nroma >= 5) {
        y_putfw(e, e->roma[0]);
        roma_shift(e);
    }
    e->roma[e->nroma++] = (char)c;
    while (e->nroma > 0) {
        int pfx;
        int ex = roma_look(e->roma, e->nroma, &pfx);
        int c0 = e->roma[0];
        if (ex >= 0) {
            y_put(e, g_roma[ex].out.b, g_roma[ex].out.n);
            e->nroma = 0;
            return;
        }
        if (pfx)
            return;
        if (e->nroma >= 2 && c0 == e->roma[1] && c0 >= 'b' && c0 <= 'z' && !strchr("aiueon", c0)) {
            y_putk(e, K_XTU);
        } else if (c0 == 'n' && e->nroma >= 2) {
            y_putk(e, K_N);
        } else {
            y_putfw(e, c0);
        }
        roma_shift(e);
    }
}

static void roma_flush(KkEng* e)
{
    while (e->nroma > 0) {
        if (e->roma[0] == 'n')
            y_putk(e, K_N);
        else
            y_putfw(e, e->roma[0]);
        roma_shift(e);
    }
}

static void ch_feed(KkEng* e, int c)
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

static void hk_feed(KkEng* e, int c)
{
    if (c == 0xDE || c == 0xDF) {
        int v = 0;
        if (e->ny > 0 && is_kana(e->y[e->ny - 1]))
            v = kk_voice(e->y[e->ny - 1], c == 0xDE ? 1 : 2);
        if (v) {
            e->y[e->ny - 1] = (unsigned char)v;
        } else {
            unsigned char b[2];
            b[0] = 0x81;
            b[1] = (unsigned char)(c == 0xDE ? 0x4A : 0x4B);
            y_put(e, b, 2);
        }
        return;
    }
    y_put(e, g_hk[c - 0xA1].b, g_hk[c - 0xA1].n);
}

static void reach(KkEng const* e, int from, int lim, unsigned char* r, int mode)
{
    unsigned char rv[KE_MAXY + 1];
    int pos;
    int i;
    memset(r, 0, KE_MAXY + 1);
    memset(rv, 0, sizeof rv);
    r[from] = 1;
    rv[from] = (unsigned char)(mode != RM_NOUN);
    for (pos = from; pos < lim; ++pos) {
        if (!r[pos])
            continue;
        for (i = 0; i < g_nfuz; ++i) {
            KkSeq const* f = &g_fuz[i];
            if ((f->f & KS_VERB) && !rv[pos])
                continue;
            if (pos == from) {
                if (mode != RM_NOUN && (f->f & KS_NOUN))
                    continue;
                if (mode == RM_ONBIN && f->b[0] != 0x1F && f->b[0] != 0x20 && f->b[0] != 0x26 && f->b[0] != 0x27)
                    continue;
            }
            if (pos + f->n <= lim && memcmp(e->y + pos, f->b, f->n) == 0) {
                if (!r[pos + f->n] || r[pos + f->n] > r[pos] + 1)
                    r[pos + f->n] = (unsigned char)(r[pos] + 1);
                if (f->f & (KS_VERB | KS_VERBAL))
                    rv[pos + f->n] = 1;
            }
        }
    }
}

static int kana_lim(KkEng const* e, int st)
{
    int i = st;
    while (i < e->ny && is_kana(e->y[i]))
        ++i;
    return i;
}

static void cand_add(KkEng* e, unsigned char const* t, int tl, unsigned char const* tail, int nl, int cost)
{
    unsigned char buf[KE_TXT];
    int n = tl + nl;
    int i;
    if (n > KE_TXT || e->ncand >= KE_MAXC)
        return;
    memcpy(buf, t, (size_t)tl);
    memcpy(buf + tl, tail, (size_t)nl);
    for (i = 0; i < e->ncand; ++i) {
        if (e->cn[i] == n && memcmp(e->ct[i], buf, (size_t)n) == 0)
            return;
    }
    memcpy(e->ct[e->ncand], buf, (size_t)n);
    e->cn[e->ncand] = (unsigned char)n;
    s_ccost[e->ncand] = (unsigned short)cost;
    ++e->ncand;
}

static int seg_cost(int p, int wc, int fq, int nf)
{
    int c = C_SEG + (7 - fq);
    if (nf > 1)
        c += C_FUZ * (nf - 1);
    if (p == 1 && wc == WC_N)
        c += C_ONE;
    if (wc != WC_N)
        c += C_CONJ;
    if (p == 0)
        c += C_BUILTIN;
    return c;
}

static void scan_ent(KkEng* e, int st, int lim, int L, unsigned short* ec, int p, int cb, unsigned char const* tx, int tl)
{
    unsigned char r[KE_MAXY + 1];
    int wc = cb & 31;
    int fq = cb >> 5;
    int ne = wc == WC_N ? 1 : g_nend[wc];
    int hira = C_HIRA;
    int j;
    for (j = 0; j < tl; ++j) {
        if (!is_kana(tx[j]))
            hira = 0;
    }
    for (j = 0; j < ne; ++j) {
        int ie = st + p;
        int mode = RM_NOUN;
        if (wc != WC_N) {
            KkSeq const* es = &g_end[wc][j];
            if (ie + es->n > lim || memcmp(e->y + ie, es->b, es->n) != 0)
                continue;
            ie += es->n;
            mode = (es->f & KS_ONBIN) ? RM_ONBIN : RM_CONJ;
        }
        if (ie == st)
            continue;
        reach(e, ie, lim, r, mode);
        if (mode == RM_ONBIN)
            r[ie] = 0;
        if (L == 0) {
            int end;
            for (end = ie; end <= lim; ++end) {
                int c;
                if (!r[end])
                    continue;
                c = seg_cost(p, wc, fq, r[end] - 1) + hira;
                if (c < ec[end])
                    ec[end] = (unsigned short)c;
            }
        } else if (st + L <= lim && st + L >= ie && r[st + L]) {
            cand_add(e, tx, tl, e->y + st + p, L - p, seg_cost(p, wc, fq, r[st + L] - 1) + hira);
        }
    }
}

static void scan(KkEng* e, int st, int lim, int L, unsigned short* ec)
{
    int p;
    scan_ent(e, st, lim, L, ec, 0, WC_SX | (3 << 5), 0, 0);
    for (p = 1; p <= 15 && st + p <= lim; ++p) {
        int nc;
        int i;
        unsigned char const* q = kkd_find(&e->dic, e->y + st, p, &nc);
        if (!q)
            continue;
        for (i = 0; i < nc; ++i) {
            int h = *q++;
            int tl = h & 15;
            int wc = WC_N;
            unsigned char const* tx;
            if (tl == 0)
                tl = *q++;
            if (h & 0x80)
                wc = *q++;
            if (tl == 0) {
                tx = e->y + st;
                tl = p;
            } else {
                tx = q;
                q += tl;
            }
            scan_ent(e, st, lim, L, ec, p, wc | (((h >> 4) & 7) << 5), tx, tl);
        }
    }
}

static int dp_run(KkEng* e, int st, int lim, unsigned char* ends)
{
    unsigned short cost[KE_MAXY + 1];
    unsigned char prev[KE_MAXY + 1];
    unsigned short ec[KE_MAXY + 1];
    unsigned char r[KE_MAXY + 1];
    int i;
    int n = 0;
    for (i = st; i <= lim; ++i)
        cost[i] = C_INF;
    cost[st] = 0;
    for (i = st; i < lim; ++i) {
        int k;
        if (cost[i] == C_INF)
            continue;
        for (k = i; k <= lim; ++k)
            ec[k] = C_INF;
        scan(e, i, lim, 0, ec);
        reach(e, i, lim, r, RM_NOUN);
        for (k = i + 1; k <= lim; ++k) {
            unsigned int c = ec[k];
            if (r[k] && C_FUZONLY + C_FUZ * (r[k] - 2) < (int)c)
                c = (unsigned int)(C_FUZONLY + C_FUZ * (r[k] - 2));
            if (k == i + 1 && c > C_UNK)
                c = C_UNK;
            if (c == C_INF)
                continue;
            c += cost[i];
            if (c < cost[k]) {
                cost[k] = (unsigned short)c;
                prev[k] = (unsigned char)i;
            }
        }
    }
    for (i = lim; i > st; i = prev[i])
        ends[n++] = (unsigned char)i;
    for (i = 0; i < n / 2; ++i) {
        unsigned char t = ends[i];
        ends[i] = ends[n - 1 - i];
        ends[n - 1 - i] = t;
    }
    return n;
}

static void cand_sort(KkEng* e)
{
    int i;
    for (i = 1; i < e->ncand; ++i) {
        unsigned char t[KE_TXT];
        unsigned char n = e->cn[i];
        unsigned short c = s_ccost[i];
        int j = i;
        memcpy(t, e->ct[i], n);
        while (j > 0 && s_ccost[j - 1] > c) {
            memcpy(e->ct[j], e->ct[j - 1], e->cn[j - 1]);
            e->cn[j] = e->cn[j - 1];
            s_ccost[j] = s_ccost[j - 1];
            --j;
        }
        memcpy(e->ct[j], t, n);
        e->cn[j] = n;
        s_ccost[j] = c;
    }
}

static int to_kata(unsigned char const* y, int n, unsigned char* t, int max)
{
    int i = 0;
    int o = 0;
    while (i < n) {
        if (is_kana(y[i])) {
            int c = 0;
            if (o + 2 > max)
                return -1;
            t[o] = KT_KATA;
            while (i + c < n && is_kana(y[i + c]) && c < 255 && o + 2 + c < max) {
                t[o + 2 + c] = y[i + c];
                ++c;
            }
            t[o + 1] = (unsigned char)c;
            o += 2 + c;
            i += c;
        } else {
            if (o + 2 > max)
                return -1;
            t[o++] = y[i++];
            t[o++] = y[i++];
        }
    }
    return o;
}

static void cand_front(KkEng* e, int k)
{
    unsigned char t[KE_TXT];
    unsigned char n = e->cn[k];
    memcpy(t, e->ct[k], n);
    for (; k > 0; --k) {
        memcpy(e->ct[k], e->ct[k - 1], e->cn[k - 1]);
        e->cn[k] = e->cn[k - 1];
    }
    memcpy(e->ct[0], t, n);
    e->cn[0] = n;
}

static void learn_apply(KkEng* e, unsigned char const* y, int ny)
{
    int off[KE_LRN / 4];
    int no = 0;
    int p = 0;
    while (p < e->nlrn && no < KE_LRN / 4) {
        off[no++] = p;
        p += 2 + e->lrn[p] + e->lrn[p + 1 + e->lrn[p]];
    }
    while (no-- > 0) {
        unsigned char const* q = e->lrn + off[no];
        int i;
        if (q[0] != ny || memcmp(q + 1, y, (size_t)ny) != 0)
            continue;
        q += 1 + ny;
        for (i = 0; i < e->ncand; ++i) {
            if (e->cn[i] == q[0] && memcmp(e->ct[i], q + 1, q[0]) == 0) {
                cand_front(e, i);
                break;
            }
        }
    }
}

static void learn_add(KkEng* e, unsigned char const* y, int ny, unsigned char const* t, int nt)
{
    int sz = 2 + ny + nt;
    int p = 0;
    while (p < e->nlrn) {
        int n = 2 + e->lrn[p] + e->lrn[p + 1 + e->lrn[p]];
        if (n == sz && e->lrn[p] == ny && memcmp(e->lrn + p + 1, y, (size_t)ny) == 0
            && memcmp(e->lrn + p + 2 + ny, t, (size_t)nt) == 0) {
            memmove(e->lrn + p, e->lrn + p + n, (size_t)(e->nlrn - p - n));
            e->nlrn -= n;
            break;
        }
        p += n;
    }
    if (sz > KE_LRN)
        return;
    while (e->nlrn + sz > KE_LRN) {
        int last = 0;
        p = 0;
        while (p < e->nlrn) {
            last = p;
            p += 2 + e->lrn[p] + e->lrn[p + 1 + e->lrn[p]];
        }
        e->nlrn = last;
    }
    memmove(e->lrn + sz, e->lrn, (size_t)e->nlrn);
    e->lrn[0] = (unsigned char)ny;
    memcpy(e->lrn + 1, y, (size_t)ny);
    e->lrn[1 + ny] = (unsigned char)nt;
    memcpy(e->lrn + 2 + ny, t, (size_t)nt);
    e->nlrn += sz;
}

static void seg_text(KkEng* e, KkSeg* s)
{
    if (s->sel < e->ncand) {
        s->nt = e->cn[s->sel];
        memcpy(s->t, e->ct[s->sel], s->nt);
    }
}

static void build_list(KkEng* e, int si)
{
    KkSeg* s = &e->seg[si];
    unsigned char k[KE_TXT];
    int n;
    e->ncand = 0;
    if (is_kana(e->y[s->st])) {
        int lim = kana_lim(e, s->st);
        scan(e, s->st, lim, s->len, 0);
        cand_sort(e);
    }
    if (s->len <= KE_TXT)
        cand_add(e, e->y + s->st, s->len, 0, 0, C_INF);
    n = to_kata(e->y + s->st, s->len, k, KE_TXT);
    if (n > 0)
        cand_add(e, k, n, 0, 0, C_INF);
    learn_apply(e, e->y + s->st, s->len);
    if (s->sel >= e->ncand)
        s->sel = 0;
}

static void resegment(KkEng* e, int i, int pos)
{
    unsigned char ends[KE_MAXY];
    int ne = 0;
    int k = 0;
    e->nseg = i;
    while (pos < e->ny && e->nseg < KE_MAXSEG) {
        KkSeg* s = &e->seg[e->nseg];
        int len = 0;
        if (k < ne) {
            len = ends[k++] - pos;
        } else if (!is_kana(e->y[pos])) {
            while (pos + len < e->ny && !is_kana(e->y[pos + len]))
                len += 2;
        } else {
            ne = dp_run(e, pos, kana_lim(e, pos), ends);
            k = 1;
            len = ends[0] - pos;
        }
        if (e->nseg == KE_MAXSEG - 1)
            len = e->ny - pos;
        s->st = (unsigned char)pos;
        s->len = (unsigned char)len;
        s->sel = 0;
        build_list(e, e->nseg);
        seg_text(e, s);
        ++e->nseg;
        pos += len;
    }
    if (e->focus >= e->nseg)
        e->focus = e->nseg - 1;
    build_list(e, e->focus);
}

static void clear(KkEng* e)
{
    e->nroma = 0;
    e->ny = 0;
    e->nraw = 0;
    e->conv = 0;
    e->nseg = 0;
    e->focus = 0;
    e->ncand = 0;
}

static void out_put(KkEng* e, unsigned char const* t, int n)
{
    int r = kke_text_out(t, n, e->out + e->nout, KE_OUT - e->nout);
    if (r > 0)
        e->nout += r;
}

static void commit(KkEng* e)
{
    int i;
    if (!e->conv) {
        roma_flush(e);
        out_put(e, e->y, e->ny);
    } else {
        for (i = 0; i < e->nseg; ++i) {
            KkSeg* s = &e->seg[i];
            out_put(e, s->t, s->nt);
            if (s->sel > 0 && is_kana(e->y[s->st]))
                learn_add(e, e->y + s->st, s->len, s->t, s->nt);
        }
    }
    clear(e);
}

static void transform(KkEng* e, KkSeg* s, int key)
{
    unsigned char const* y = e->y + s->st;
    int n = 0;
    int i;
    switch (key) {
    case KK_F6:
        if (s->len <= KE_TXT) {
            memcpy(s->t, y, s->len);
            n = s->len;
        }
        break;
    case KK_F7:
        n = to_kata(y, s->len, s->t, KE_TXT);
        break;
    case KK_F8:
        {
            int hn = kk_text_hkata(y, s->len, s->t + 2, KE_TXT - 2);
            if (hn > 0) {
                s->t[0] = KT_RAW;
                s->t[1] = (unsigned char)hn;
                n = 2 + hn;
            }
        }
        break;
    case KK_F9:
        if (e->nseg == 1 && e->nraw > 0 && e->nraw * 2 <= KE_TXT) {
            for (i = 0; i < e->nraw; ++i) {
                unsigned int v = g_fwascii[e->raw[i] - 0x20];
                s->t[n++] = (unsigned char)(v >> 8);
                s->t[n++] = (unsigned char)v;
            }
        }
        break;
    case KK_F10:
        if (e->nseg == 1 && e->nraw > 0 && e->nraw + 2 <= KE_TXT) {
            s->t[0] = KT_RAW;
            s->t[1] = (unsigned char)e->nraw;
            memcpy(s->t + 2, e->raw, (size_t)e->nraw);
            n = 2 + e->nraw;
        }
        break;
    default:
        break;
    }
    if (n > 0) {
        s->nt = (unsigned char)n;
        e->ncand = 0;
    }
}

void kke_init(KkEng* e)
{
    KkDic d = e->dic;
    memset(e, 0, sizeof *e);
    e->dic = d;
}

int kke_busy(KkEng const* e)
{
    return e->ny > 0 || e->nroma > 0;
}

static void y_bs(KkEng* e)
{
    int i = 0;
    int last = 0;
    while (i < e->ny) {
        last = i;
        i += is_kana(e->y[i]) ? 1 : 2;
    }
    e->ny = last;
}

static int key_input(KkEng* e, int key)
{
    if (!kke_busy(e)) {
        e->alpha = 0;
        if (key >= 0x21 && key <= 0x7E) {
            e->nraw = 0;
            e->raw[e->nraw++] = (char)key;
            ch_feed(e, key);
            return 1;
        }
        if (key >= 0xA1 && key <= 0xDF) {
            e->nraw = -1;
            hk_feed(e, key);
            return 1;
        }
        return 0;
    }
    if (key >= 0x21 && key <= 0x7E) {
        if (e->nraw >= 0 && e->nraw < KE_MAXY)
            e->raw[e->nraw++] = (char)key;
        ch_feed(e, key);
        return 1;
    }
    if (key >= 0xA1 && key <= 0xDF) {
        roma_flush(e);
        e->nraw = -1;
        hk_feed(e, key);
        return 1;
    }
    switch (key) {
    case 0x20:
        roma_flush(e);
        if (e->ny == 0)
            return 1;
        e->conv = 1;
        e->focus = 0;
        resegment(e, 0, 0);
        return 1;
    case KK_ENTER:
        commit(e);
        return 1;
    case KK_BS:
        if (e->nroma > 0) {
            --e->nroma;
            if (e->nraw > 0)
                --e->nraw;
        } else if (e->ny > 0) {
            y_bs(e);
            e->nraw = -1;
        }
        return 1;
    case KK_ESC:
        clear(e);
        return 1;
    case KK_F6:
    case KK_F7:
    case KK_F8:
    case KK_F9:
    case KK_F10:
        roma_flush(e);
        if (e->ny == 0)
            return 1;
        e->conv = 1;
        e->focus = 0;
        e->nseg = 1;
        e->seg[0].st = 0;
        e->seg[0].len = (unsigned char)e->ny;
        e->seg[0].sel = 0;
        e->seg[0].nt = 0;
        transform(e, &e->seg[0], key);
        if (e->seg[0].nt == 0) {
            build_list(e, 0);
            seg_text(e, &e->seg[0]);
        }
        return 1;
    default:
        return 1;
    }
}

static int step(KkEng const* e, int pos)
{
    return is_kana(e->y[pos]) ? 1 : 2;
}

int kke_key(KkEng* e, int key)
{
    KkSeg* f;
    if (!e->conv)
        return key_input(e, key);
    f = &e->seg[e->focus];
    if ((key >= 0x21 && key <= 0x7E) || (key >= 0xA1 && key <= 0xDF)) {
        commit(e);
        return key_input(e, key);
    }
    switch (key) {
    case 0x20:
    case KK_DOWN:
        if (e->ncand == 0) {
            build_list(e, e->focus);
            f->sel = 0;
        } else {
            f->sel = (unsigned char)((f->sel + 1) % e->ncand);
        }
        seg_text(e, f);
        return 1;
    case KK_UP:
        if (e->ncand == 0) {
            build_list(e, e->focus);
            f->sel = 0;
        } else {
            f->sel = (unsigned char)((f->sel + e->ncand - 1) % e->ncand);
        }
        seg_text(e, f);
        return 1;
    case KK_LEFT:
        if (f->len > step(e, f->st)) {
            int p = f->st;
            int last = p;
            while (p < f->st + f->len) {
                last = p;
                p += step(e, p);
            }
            f->len = (unsigned char)(last - f->st);
            f->sel = 0;
            build_list(e, e->focus);
            seg_text(e, f);
            resegment(e, e->focus + 1, f->st + f->len);
            seg_text(e, f);
        }
        return 1;
    case KK_RIGHT:
        if (f->st + f->len < e->ny) {
            f->len = (unsigned char)(f->len + step(e, f->st + f->len));
            f->sel = 0;
            build_list(e, e->focus);
            seg_text(e, f);
            resegment(e, e->focus + 1, f->st + f->len);
            seg_text(e, f);
        }
        return 1;
    case KK_TAB:
        e->focus = (e->focus + 1) % e->nseg;
        build_list(e, e->focus);
        return 1;
    case KK_ENTER:
        commit(e);
        return 1;
    case KK_BS:
    case KK_ESC:
        e->conv = 0;
        e->nseg = 0;
        e->ncand = 0;
        return 1;
    case KK_F6:
    case KK_F7:
    case KK_F8:
    case KK_F9:
    case KK_F10:
        transform(e, f, key);
        return 1;
    default:
        return 1;
    }
}

int kke_disp(KkEng const* e, unsigned char* txt, unsigned char* attr, int max, int* cur)
{
    int n = 0;
    int i;
    *cur = 0;
    if (!e->conv) {
        int r = kke_text_out(e->y, e->ny, txt, max);
        if (r > 0)
            n = r;
        for (i = 0; i < e->nroma && n < max; ++i)
            txt[n++] = (unsigned char)e->roma[i];
        memset(attr, 0, (size_t)n);
        *cur = n;
        return n;
    }
    for (i = 0; i < e->nseg; ++i) {
        int r = kke_text_out(e->seg[i].t, e->seg[i].nt, txt + n, max - n);
        if (r < 0)
            break;
        if (i == e->focus)
            *cur = n;
        memset(attr + n, i == e->focus ? 2 : 1, (size_t)r);
        n += r;
    }
    return n;
}
