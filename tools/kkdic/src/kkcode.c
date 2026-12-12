/* kkcode.c: kana codes, Shift_JIS / JIS, table compilation */
#include <string.h>
#include "kkdic.h"

KkRoma g_roma[400];
int    g_nroma;
KkSeq  g_end[WC_MAX][KK_MAXEND];
int    g_nend[WC_MAX];
KkSeq  g_fuz[160];
int    g_nfuz;
KkSeq  g_hk[0x3D];
unsigned short g_hkrev[K_LAST + 1];

static int kname_code(char const* s, size_t n)
{
    int i;
    if (n == 1 && s[0] == '-')
        return K_CHO;
    if (n == 2 && s[0] == 'v' && s[1] == 'u')
        return K_VU;
    for (i = 0; i < K_N; ++i) {
        if (strlen(g_kname[i]) == n && memcmp(g_kname[i], s, n) == 0)
            return i + 1;
    }
    return -1;
}

static int hexval(char const* s, int n)
{
    int v = 0;
    int i;
    for (i = 0; i < n; ++i) {
        int c = s[i];
        v <<= 4;
        if (c >= '0' && c <= '9') {
            v += c - '0';
        } else if (c >= 'A' && c <= 'F') {
            v += c - 'A' + 10;
        } else {
            return -1;
        }
    }
    return v;
}

int kk_def_parse(char const* def, unsigned char* out, int max)
{
    int n = 0;
    char const* p = def;
    while (*p) {
        char const* q;
        size_t len;
        while (*p == ' ')
            ++p;
        if (*p == 0)
            break;
        q = p;
        while (*q && *q != ' ')
            ++q;
        len = (size_t)(q - p);
        if (*p == '@') {
            int v = (len == 5) ? hexval(p + 1, 4) : -1;
            if (v < 0 || n + 2 > max)
                return -1;
            out[n++] = (unsigned char)(v >> 8);
            out[n++] = (unsigned char)v;
        } else {
            int k = kname_code(p, len);
            if (k < 0 || n + 1 > max)
                return -1;
            out[n++] = (unsigned char)k;
        }
        p = q;
    }
    return n;
}

static int seq_set(KkSeq* sq, char const* def, size_t len)
{
    char buf[64];
    int n;
    sq->f = 0;
    if (len > 0 && (*def == '*' || *def == '#' || *def == '+' || *def == '!')) {
        sq->f = *def == '*' ? KS_VERB : *def == '#' ? KS_NOUN : *def == '+' ? KS_ONBIN : KS_VERBAL;
        ++def;
        --len;
    }
    if (len >= sizeof buf)
        return -1;
    memcpy(buf, def, len);
    buf[len] = 0;
    n = kk_def_parse(buf, sq->b, KK_MAXDEF);
    if (n < 0)
        return -1;
    sq->n = (unsigned char)n;
    return n;
}

int kk_tab_init(void)
{
    int i;
    int w;
    g_nroma = 0;
    for (i = 0; g_romadef[i].key; ++i) {
        KkRoma* r = &g_roma[g_nroma++];
        strcpy(r->key, g_romadef[i].key);
        if (seq_set(&r->out, g_romadef[i].def, strlen(g_romadef[i].def)) < 0)
            return -1;
    }
    for (w = 0; w < WC_MAX; ++w) {
        char const* p = g_enddef[w];
        g_nend[w] = 0;
        if (w == WC_N)
            continue;
        for (;;) {
            char const* q = strchr(p, '/');
            size_t len = q ? (size_t)(q - p) : strlen(p);
            if (seq_set(&g_end[w][g_nend[w]++], p, len) < 0)
                return -1;
            if (!q)
                break;
            p = q + 1;
        }
    }
    g_nfuz = 0;
    for (i = 0; g_fuzdef[i]; ++i) {
        if (seq_set(&g_fuz[g_nfuz++], g_fuzdef[i], strlen(g_fuzdef[i])) < 0)
            return -1;
    }
    for (i = 1; i < g_nfuz; ++i) {
        KkSeq t = g_fuz[i];
        int j = i;
        while (j > 0 && g_fuz[j - 1].n < t.n) {
            g_fuz[j] = g_fuz[j - 1];
            --j;
        }
        g_fuz[j] = t;
    }
    memset(g_hkrev, 0, sizeof g_hkrev);
    for (i = 0; g_hkdef[i]; ++i) {
        if (seq_set(&g_hk[i], g_hkdef[i], strlen(g_hkdef[i])) < 0)
            return -1;
        if (g_hk[i].n == 1)
            g_hkrev[g_hk[i].b[0]] = (unsigned short)(0xA1 + i);
    }
    for (i = 1; i <= K_N; ++i) {
        int v;
        if (g_hkrev[i] == 0 || g_hkrev[i] > 0xFF)
            continue;
        v = kk_voice(i, 1);
        if (v && !g_hkrev[v])
            g_hkrev[v] = (unsigned short)(g_hkrev[i] | 0xDE00);
        v = kk_voice(i, 2);
        if (v && !g_hkrev[v])
            g_hkrev[v] = (unsigned short)(g_hkrev[i] | 0xDF00);
    }
    g_hkrev[0x4E] = g_hkrev[0x4F];
    g_hkrev[0x50] = g_hkrev[0x04];
    g_hkrev[0x51] = g_hkrev[0x08];
    return 0;
}

int kk_voice(int k, int mark)
{
    if (mark == 1) {
        if (k == K_U)
            return K_VU;
        if (k >= 0x0B && k <= 0x1D && (k & 1))
            return k + 1;
        if (k == 0x1F || k == 0x21 || k == 0x24 || k == 0x26 || k == 0x28)
            return k + 1;
    }
    if (k == 0x2F || k == 0x32 || k == 0x35 || k == 0x38 || k == 0x3B)
        return k + mark;
    return 0;
}

unsigned int kk_sjis_jis(unsigned int c)
{
    unsigned int c1 = c >> 8;
    unsigned int c2 = c & 0xFF;
    if (c1 >= 0xE0)
        c1 -= 0x40;
    c1 = (c1 - 0x81) * 2 + 0x21;
    if (c2 >= 0x9F) {
        ++c1;
        c2 -= 0x7E;
    } else {
        if (c2 >= 0x80)
            --c2;
        c2 -= 0x1F;
    }
    return (c1 << 8) | c2;
}

unsigned int kk_jis_sjis(unsigned int j)
{
    unsigned int j1 = j >> 8;
    unsigned int j2 = j & 0xFF;
    unsigned int s1 = ((j1 - 0x21) >> 1) + 0x81;
    unsigned int s2;
    if (s1 > 0x9F)
        s1 += 0x40;
    if (j1 & 1) {
        s2 = j2 + 0x1F;
        if (s2 >= 0x7F)
            ++s2;
    } else {
        s2 = j2 + 0x7E;
    }
    return (s1 << 8) | s2;
}

int kk_jis_level(unsigned int jis)
{
    unsigned int r = jis >> 8;
    unsigned int c = jis & 0xFF;
    if (c < 0x21 || c > 0x7E)
        return -1;
    if (r >= 0x21 && r <= 0x28)
        return 0;
    if (r >= 0x30 && r <= 0x4F)
        return 1;
    if (r >= 0x50 && r <= 0x74)
        return 2;
    return -1;
}

static int put2(unsigned char* out, int n, int max, unsigned int c)
{
    if (n + 2 > max)
        return -1;
    out[n] = (unsigned char)(c >> 8);
    out[n + 1] = (unsigned char)c;
    return n + 2;
}

static unsigned int kana_sjis(int k, int kata)
{
    if (k == K_CHO)
        return 0x815B;
    if (k == K_VU)
        return 0x8394;
    if (kata)
        return kk_jis_sjis(0x2520 + k);
    return 0x829E + k;
}

static int text_conv(unsigned char const* t, int n, unsigned char* out, int max, int mode)
{
    int i = 0;
    int o = 0;
    while (i < n && o >= 0) {
        int b = t[i];
        if (b >= 1 && b <= K_LAST) {
            if (mode == 2) {
                unsigned int h = g_hkrev[b];
                if (o + 2 > max)
                    return -1;
                out[o++] = (unsigned char)h;
                if (h >> 8)
                    out[o++] = (unsigned char)(h >> 8);
            } else {
                o = put2(out, o, max, kana_sjis(b, mode));
            }
            ++i;
        } else if (b == KT_KATA && i + 1 < n) {
            int c = t[i + 1];
            int j;
            i += 2;
            for (j = 0; j < c && i < n && o >= 0; ++j, ++i)
                o = put2(out, o, max, kana_sjis(t[i], 1));
        } else if (b >= 0x81 && i + 1 < n) {
            unsigned int c = ((unsigned int)b << 8) | t[i + 1];
            if (mode == 2) {
                int k;
                for (k = 0; k < 5; ++k) {
                    if (g_hk[k].b[0] == b && g_hk[k].b[1] == t[i + 1])
                        break;
                }
                if (k < 5) {
                    if (o + 1 > max)
                        return -1;
                    out[o++] = (unsigned char)(0xA1 + k);
                    i += 2;
                    continue;
                }
            }
            o = put2(out, o, max, c);
            i += 2;
        } else {
            ++i;
        }
    }
    return o;
}

int kk_text_sjis(unsigned char const* t, int n, unsigned char* out, int max)
{
    return text_conv(t, n, out, max, 0);
}

int kk_text_kata(unsigned char const* t, int n, unsigned char* out, int max)
{
    return text_conv(t, n, out, max, 1);
}

int kk_text_hkata(unsigned char const* t, int n, unsigned char* out, int max)
{
    return text_conv(t, n, out, max, 2);
}
