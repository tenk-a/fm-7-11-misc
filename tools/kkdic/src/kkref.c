/* kkref.c: run key scripts through the reference engine (TKK: tkkref) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef TKK
#include "tkk.h"
#define ENG         TkEng
#define ENG_INIT    tkk_init
#define ENG_KEY     tkk_key
#define ENG_BUSY    tkk_busy
#define ENG_DISP    tkk_disp
#define TAB_INIT    tkk_tab_init
#define DIC_OPEN    tkd_open
#define DIC_MAGIC   "TKK1"
#define NAME        "tkkref"
#else
#include "kkeng.h"
#define ENG         KkEng
#define ENG_INIT    kke_init
#define ENG_KEY     kke_key
#define ENG_BUSY    kke_busy
#define ENG_DISP    kke_disp
#define TAB_INIT    kk_tab_init
#define DIC_OPEN    kkd_open
#define DIC_MAGIC   "KKD1"
#define NAME        "kkref"
#endif

static ENG   s_e;
static int   s_verbose;
static FILE* s_kb;
static unsigned char s_ob[4096];
static int   s_nob;

static void kb_put(int k)
{
    if (s_kb) {
        fputc(k & 0xFF, s_kb);
        fputc((k >> 8) & 0xFF, s_kb);
    }
}

static struct { char const* n; int k; } const s_tok[] = {
    { "CR", KK_ENTER }, { "BS", KK_BS }, { "ESC", KK_ESC }, { "L", KK_LEFT }, { "R", KK_RIGHT },
    { "U", KK_UP }, { "D", KK_DOWN }, { "TAB", KK_TAB }, { "SP", 0x20 },
    { "F6", KK_F6 }, { "F7", KK_F7 }, { "F8", KK_F8 }, { "F9", KK_F9 }, { "F10", KK_F10 },
    { 0, 0 }
};

static void show(void)
{
    unsigned char t[KE_DISP];
    unsigned char a[KE_DISP];
    int cur;
    int n = ENG_DISP(&s_e, t, a, KE_DISP, &cur);
    int i;
    int pa = -1;
    fputs("  ", stdout);
    for (i = 0; i < n; ++i) {
        if (a[i] != pa) {
            if (pa == 2)
                fputc(']', stdout);
            else if (pa == 1)
                fputc('|', stdout);
            if (a[i] == 2)
                fputc('[', stdout);
            pa = a[i];
        }
        fputc(t[i], stdout);
    }
    if (pa == 2)
        fputc(']', stdout);
    if (s_e.conv) {
#ifdef TKK
        printf("    %d/%d n%d", s_e.len, s_e.sel, s_e.nc);
#else
        fputs("   ", stdout);
        for (i = 0; i < s_e.nseg; ++i)
            printf(" %d:%d/%d", s_e.seg[i].st, s_e.seg[i].len, s_e.seg[i].sel);
        printf(" f%d n%d", s_e.focus, s_e.ncand);
#endif
    }
    fputc('\n', stdout);
}

static void key(int k)
{
    int used;
    kb_put(k);
    used = ENG_KEY(&s_e, k);
    if (s_nob + s_e.nout <= (int)sizeof s_ob) {
        memcpy(s_ob + s_nob, s_e.out, (size_t)s_e.nout);
        s_nob += s_e.nout;
    }
    s_e.nout = 0;
    if (!used && k < 0x100 && s_nob < (int)sizeof s_ob)
        s_ob[s_nob++] = (unsigned char)k;
    if (s_verbose)
        show();
}

static void run(char const* p)
{
    while (*p) {
        if (*p == '{' && p[1] == '{') {
            key('{');
            p += 2;
        } else if (*p == '{') {
            char const* q = strchr(p, '}');
            char b[8];
            int i;
            size_t n;
            if (!q || (n = (size_t)(q - p - 1)) >= sizeof b) {
                fprintf(stderr, NAME ": bad token at %s\n", p);
                exit(2);
            }
            memcpy(b, p + 1, n);
            b[n] = 0;
            for (i = 0; s_tok[i].n; ++i) {
                if (strcmp(b, s_tok[i].n) == 0)
                    break;
            }
            if (s_tok[i].n)
                key(s_tok[i].k);
            else
                key((int)strtol(b, 0, 16));
            p = q + 1;
        } else {
            key((unsigned char)*p++);
        }
    }
    kb_put(0xFFFF);
    fwrite(s_ob, 1, (size_t)s_nob, stdout);
    fputc('\n', stdout);
    if (ENG_BUSY(&s_e))
        show();
    s_nob = 0;
}

int main(int argc, char** argv)
{
    FILE* fp;
    long sz;
    unsigned char* img;
    int i = 1;
    char line[1024];
    int keep = 0;
    while (i < argc && argv[i][0] == '-') {
        if (strcmp(argv[i], "-v") == 0)
            s_verbose = 1;
        else if (strcmp(argv[i], "-k") == 0)
            keep = 1;
        else if (strcmp(argv[i], "-b") == 0 && i + 1 < argc) {
            s_kb = fopen(argv[++i], "wb");
            if (!s_kb) {
                fprintf(stderr, NAME ":cannot create %s\n", argv[i]);
                return 1;
            }
        } else
            break;
        ++i;
    }
    if (i >= argc || TAB_INIT() < 0) {
        fprintf(stderr, "usage: " NAME " [-v] [-k] [-b KEYS] DIC [SCRIPT...]\n"
                        "  (no SCRIPT: one per line from stdin)\n"
                        "  keys: text, {SP} {CR} {BS} {ESC} {L} {R} {U} {D} {TAB} {F6}-{F10},\n"
                        "        {hh} = byte hh\n"
                        "  -v show the preedit after each key, -k keep learning across scripts\n"
                        "  -b write the keys as 16-bit words (FFFFh ends a script) for KKTEST.COM\n");
        return 2;
    }
    fp = fopen(argv[i], "rb");
    if (!fp) {
        fprintf(stderr, NAME ":cannot open %s\n", argv[i]);
        return 1;
    }
    fseek(fp, 0, SEEK_END);
    sz = ftell(fp);
    fseek(fp, 0, SEEK_SET);
    img = (unsigned char*)malloc((size_t)sz);
    if (!img || fread(img, 1, (size_t)sz, fp) != (size_t)sz) {
        fprintf(stderr, NAME ":cannot read %s\n", argv[i]);
        return 1;
    }
    fclose(fp);
    if (DIC_OPEN(&s_e.dic, img, sz) < 0) {
        fprintf(stderr, NAME ":%s is not a " DIC_MAGIC " dictionary\n", argv[i]);
        return 1;
    }
    ENG_INIT(&s_e);
    ++i;
    if (i < argc) {
        for (; i < argc; ++i) {
            if (!keep) {
                ENG_INIT(&s_e);
            }
            run(argv[i]);
        }
        return 0;
    }
    while (fgets(line, sizeof line, stdin)) {
        size_t n = strlen(line);
        while (n > 0 && (line[n - 1] == '\n' || line[n - 1] == '\r'))
            line[--n] = 0;
        if (n == 0 || line[0] == '#')
            continue;
        if (!keep)
            ENG_INIT(&s_e);
        run(line);
    }
    return 0;
}
