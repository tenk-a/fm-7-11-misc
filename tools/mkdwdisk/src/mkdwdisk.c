/* mkdwdisk - FAT12 disk images: the DriveWire disk of FMDW.SYS (320KB-32MB, 512-byte sectors) and the usual floppy formats */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <time.h>
#include <sys/stat.h>
#include <dirent.h>

enum {
    FATMAX  = 0xFF8,
    MAXCLU  = 4084,
    MINSEC  = 640,
    MAXSEC  = 65535,
    DEFSEC  = 61479,
    MAXCLUB = 32768
};

typedef struct Vol {
    unsigned ss, spc, rsv, nfat, rent, spf, spt, heads, media;
    unsigned long total;
    unsigned rootsec, data0, nclu, club;
} Vol;

static struct { char const* name; unsigned cyl, spt, ss; } const s_fmt[] = {
    {"2d", 40, 9, 512}, {"2dd", 80, 9, 512}, {"2hd", 80, 18, 512}, {"2hc", 80, 15, 512},
    {"2d256", 40, 16, 256}, {"2d512", 40, 9, 512}, {"2dd256", 80, 16, 256}, {"2dd512", 80, 9, 512},
    {"2hd256", 77, 26, 256}, {"2hd512", 80, 15, 512}, {"2hd1024", 77, 8, 1024}, {"2hdjp", 77, 8, 1024},
    {0, 0, 0, 0}
};

static Vol            g_v;
static unsigned char* g_fat;
static unsigned char* g_root;
static unsigned       g_date;
static unsigned       g_time;

static void put16(unsigned char* p, unsigned v)
{
    p[0] = (unsigned char)v;
    p[1] = (unsigned char)(v >> 8);
}

static void set_now(void)
{
    time_t     t = time(NULL);
    struct tm* l = localtime(&t);
    g_date = (unsigned)(((l->tm_year - 80) << 9) | ((l->tm_mon + 1) << 5) | l->tm_mday);
    g_time = (unsigned)((l->tm_hour << 11) | (l->tm_min << 5) | (l->tm_sec / 2));
}

static void put_stamp(unsigned char* e)
{
    put16(e + 22, g_time);
    put16(e + 24, g_date);
}

static void put32(unsigned char* p, unsigned long v)
{
    put16(p, (unsigned)(v & 0xFFFF));
    put16(p + 2, (unsigned)(v >> 16));
}

static unsigned get16(unsigned char const* p)
{
    return (unsigned)p[0] | ((unsigned)p[1] << 8);
}

static unsigned long get32(unsigned char const* p)
{
    return (unsigned long)get16(p) | ((unsigned long)get16(p + 2) << 16);
}

static void fat_set(unsigned c, unsigned v)
{
    unsigned o = c * 3 / 2;
    if (c & 1) {
        g_fat[o] = (unsigned char)((g_fat[o] & 0x0F) | ((v & 0x0F) << 4));
        g_fat[o + 1] = (unsigned char)(v >> 4);
    } else {
        g_fat[o] = (unsigned char)v;
        g_fat[o + 1] = (unsigned char)((g_fat[o + 1] & 0xF0) | (v >> 8));
    }
}

static unsigned fat_get(unsigned c)
{
    unsigned o = c * 3 / 2;
    unsigned w = g_fat[o] | ((unsigned)g_fat[o + 1] << 8);
    return (c & 1) ? (w >> 4) : (w & 0xFFF);
}

static void vol_derive(Vol* v)
{
    v->rootsec = (v->rent * 32 + v->ss - 1) / v->ss;
    v->data0 = v->rsv + v->nfat * v->spf + v->rootsec;
    v->nclu = (unsigned)((v->total - v->data0) / v->spc);
    v->club = v->spc * v->ss;
}

static int vol_layout(Vol* v, unsigned club)
{
    unsigned long need, clus;
    unsigned long bytes = v->total * v->ss;
    v->rsv = 1;
    v->nfat = 2;
    if (club) {
        if (club % v->ss || club > MAXCLUB || (club / v->ss & (club / v->ss - 1))) {
            fprintf(stderr, "bad cluster size %u (a power of 2, %u-%u bytes)\n", club, v->ss, MAXCLUB);
            return -1;
        }
        v->spc = club / v->ss;
    } else {
        for (v->spc = 1; v->total / v->spc > MAXCLU; v->spc *= 2)
            ;
    }
    v->rent = bytes <= 800000UL ? 112 : (v->ss == 1024 ? 192 : 224);
    v->rootsec = (v->rent * 32 + v->ss - 1) / v->ss;
    for (v->spf = 1;; ++v->spf) {
        clus = (v->total - v->rsv - (unsigned long)v->nfat * v->spf - v->rootsec) / v->spc;
        need = ((clus + 2) * 3 + 1) / 2;
        if ((unsigned long)v->spf * v->ss >= need)
            break;
    }
    vol_derive(v);
    if (v->nclu > MAXCLU) {
        fprintf(stderr, "%u clusters: more than FAT12 has (%d); give a larger -c\n", v->nclu, MAXCLU);
        return -1;
    }
    return 0;
}

static int vol_to512(Vol* v, unsigned club)
{
    unsigned k;
    if (v->ss == 256) {
        v->ss = 512;
        v->total /= 2;
        v->spt /= 2;
        return vol_layout(v, club);
    }
    if (vol_layout(v, club))
        return -1;
    if (v->ss == 1024) {
        k = v->ss / 512;
        v->ss = 512;
        v->rsv *= k;
        v->spf *= k;
        v->spc *= k;
        v->spt *= k;
        v->total *= k;
        vol_derive(v);
    }
    if (v->club > MAXCLUB) {
        fprintf(stderr, "cluster size %u is over %u bytes\n", v->club, MAXCLUB);
        return -1;
    }
    return 0;
}

static int vol_preset(char const* name, Vol* v)
{
    int i;
    for (i = 0; s_fmt[i].name; ++i) {
        if (strcmp(s_fmt[i].name, name) != 0)
            continue;
        v->ss = s_fmt[i].ss;
        v->spt = s_fmt[i].spt;
        v->heads = 2;
        v->total = (unsigned long)s_fmt[i].cyl * 2 * s_fmt[i].spt;
        if (v->ss == 1024)
            v->media = 0xFE;
        else if (v->spt == 15)
            v->media = 0xF9;
        else if (v->spt == 18)
            v->media = 0xF0;
        else if (v->spt == 9)
            v->media = s_fmt[i].cyl >= 80 ? 0xF9 : 0xFD;
        else
            v->media = 0xFF;
        return 0;
    }
    return -1;
}

static int vol_size(char const* s, Vol* v)
{
    char* e;
    double n = strtod(s, &e);
    unsigned long sec;
    if (e == s)
        return -1;
    if (*e == 'k' || *e == 'K')
        n *= 1024.0, ++e;
    else if (*e == 'm' || *e == 'M')
        n *= 1048576.0, ++e;
    if (*e == 'b' || *e == 'B')
        ++e;
    if (*e)
        return -1;
    sec = (unsigned long)(n / 512.0);
    if (sec == MAXSEC + 1)
        sec = MAXSEC;
    if (sec < MINSEC || sec > MAXSEC) {
        fprintf(stderr, "size %s: %lu sectors, out of %d-%d (320KB-32MB)\n", s, sec, MINSEC, MAXSEC);
        return -2;
    }
    v->ss = 512;
    v->spt = 32;
    v->heads = 16;
    v->media = 0xF8;
    v->total = sec;
    return 0;
}

static void boot_sector(unsigned char* b)
{
    static unsigned char const code[] = {
        0xFA, 0x31, 0xC0, 0x8E, 0xD8, 0xBE, 0x5C, 0x7C, 0xAC, 0x08, 0xC0, 0x74, 0x09, 0xB4, 0x0E, 0xBB,
        0x07, 0x00, 0xCD, 0x10, 0xEB, 0xF2, 0xF4, 0xEB, 0xFD
    };
    memset(b, 0, g_v.ss);
    b[0] = 0xEB; b[1] = 0x3C; b[2] = 0x90;
    memcpy(b + 3, "MSDOS4.0", 8);
    put16(b + 0x0B, g_v.ss);
    b[0x0D] = (unsigned char)g_v.spc;
    put16(b + 0x0E, g_v.rsv);
    b[0x10] = (unsigned char)g_v.nfat;
    put16(b + 0x11, g_v.rent);
    put16(b + 0x13, (unsigned)g_v.total);
    b[0x15] = (unsigned char)g_v.media;
    put16(b + 0x16, g_v.spf);
    put16(b + 0x18, g_v.spt);
    put16(b + 0x1A, g_v.heads);
    b[0x24] = g_v.media == 0xF8 ? 0x80 : 0x00;
    b[0x26] = 0x29;
    put32(b + 0x27, 0x46110001UL);
    memcpy(b + 0x2B, "NO NAME    ", 11);
    memcpy(b + 0x36, "FAT12   ", 8);
    memcpy(b + 0x3E, code, sizeof(code));
    memcpy(b + 0x5C, "Not a system disk.\r\n", 21);
    b[0x1FE] = 0x55;
    b[0x1FF] = 0xAA;
}

static void dos_name(char const* path, unsigned char* out)
{
    char const* base = path;
    char const* p;
    int i, n = 0;
    for (p = path; *p; ++p) {
        if (*p == '/' || *p == '\\' || *p == ':')
            base = p + 1;
    }
    memset(out, ' ', 11);
    for (p = base; *p && *p != '.' && n < 8; ++p)
        out[n++] = (unsigned char)toupper((unsigned char)*p);
    p = strchr(base, '.');
    if (p) {
        for (++p, i = 8; *p && i < 11; ++p)
            out[i++] = (unsigned char)toupper((unsigned char)*p);
    }
}

static long file_size(FILE* fp)
{
    long n;
    fseek(fp, 0, SEEK_END);
    n = ftell(fp);
    fseek(fp, 0, SEEK_SET);
    return n;
}

static int write_zero(FILE* fp, long n)
{
    static unsigned char z[4096];
    while (n > 0) {
        long k = n > (long)sizeof(z) ? (long)sizeof(z) : n;
        if (fwrite(z, 1, (size_t)k, fp) != (size_t)k)
            return -1;
        n -= k;
    }
    return 0;
}

static int vol_alloc(void)
{
    free(g_fat);
    free(g_root);
    g_fat = (unsigned char*)calloc(g_v.spf, g_v.ss);
    g_root = (unsigned char*)calloc(g_v.rootsec, g_v.ss);
    return g_fat && g_root ? 0 : -1;
}

static int put_file(char const* path, unsigned char* e, unsigned* nxt, FILE* fo, unsigned char* buf)
{
    FILE* fi = fopen(path, "rb");
    long size;
    unsigned n, k;
    if (!fi) {
        fprintf(stderr, "cannot open %s\n", path);
        return 1;
    }
    size = file_size(fi);
    n = (unsigned)((size + g_v.club - 1) / g_v.club);
    if (*nxt - 2 + n > g_v.nclu) {
        fprintf(stderr, "the disk is full: %s\n", path);
        fclose(fi);
        return 1;
    }
    dos_name(path, e);
    e[11] = 0x20;
    put_stamp(e);
    put16(e + 0x1A, n ? *nxt : 0);
    put32(e + 0x1C, (unsigned long)size);
    for (k = 0; k < n; ++k) {
        size_t got;
        memset(buf, 0, g_v.club);
        got = fread(buf, 1, g_v.club, fi);
        (void)got;
        fat_set(*nxt + k, k == n - 1 ? 0xFFF : *nxt + k + 1);
        fseek(fo, ((long)g_v.data0 + (long)(*nxt + k - 2) * g_v.spc) * g_v.ss, SEEK_SET);
        fwrite(buf, 1, g_v.club, fo);
    }
    *nxt += n;
    fclose(fi);
    return 0;
}

static int is_dir(char const* path)
{
    struct stat st;
    return stat(path, &st) == 0 && S_ISDIR(st.st_mode);
}

static int cmp_str(void const* a, void const* b)
{
    return strcmp(*(char* const*)a, *(char* const*)b);
}

static char** list_dir(char const* path, int* pn)
{
    DIR* dp = opendir(path);
    struct dirent* de;
    char** v = (char**)malloc(sizeof(char*));
    int n = 0, cap = 1;
    if (!dp || !v) {
        fprintf(stderr, "cannot open %s\n", path);
        if (dp)
            closedir(dp);
        free(v);
        return 0;
    }
    while ((de = readdir(dp)) != 0) {
        if (de->d_name[0] == '.')
            continue;
        if (n == cap) {
            cap *= 2;
            v = (char**)realloc(v, cap * sizeof(char*));
        }
        v[n] = (char*)malloc(strlen(path) + strlen(de->d_name) + 2);
        sprintf(v[n++], "%s/%s", path, de->d_name);
    }
    closedir(dp);
    qsort(v, n, sizeof(char*), cmp_str);
    *pn = n;
    return v;
}

static int put_dir(char const* name, int nf, char** files, unsigned char* e, unsigned up, unsigned* nxt, FILE* fo, unsigned char* buf);

static int put_entry(char const* path, unsigned char* e, unsigned up, unsigned* nxt, FILE* fo, unsigned char* buf)
{
    char** v;
    int n, i, r;
    if (!is_dir(path))
        return put_file(path, e, nxt, fo, buf);
    v = list_dir(path, &n);
    if (!v)
        return 1;
    r = put_dir(path, n, v, e, up, nxt, fo, buf);
    for (i = 0; i < n; ++i)
        free(v[i]);
    free(v);
    return r;
}

static int put_dir(char const* name, int nf, char** files, unsigned char* e, unsigned up, unsigned* nxt, FILE* fo, unsigned char* buf)
{
    unsigned n = (unsigned)(((nf + 2) * 32 + g_v.club - 1) / g_v.club), first = *nxt, k;
    unsigned char* d;
    int i, r = 0;
    if (first - 2 + n > g_v.nclu) {
        fprintf(stderr, "the disk is full: %s\n", name);
        return 1;
    }
    d = (unsigned char*)calloc(n, g_v.club);
    if (!d)
        return 1;
    dos_name(name, e);
    e[11] = 0x10;
    put_stamp(e);
    put16(e + 0x1A, first);
    memset(d, ' ', 11);
    d[0] = '.';
    d[11] = 0x10;
    put_stamp(d);
    put16(d + 0x1A, first);
    memset(d + 32, ' ', 11);
    d[32] = d[33] = '.';
    d[43] = 0x10;
    put_stamp(d + 32);
    put16(d + 58, up);
    for (k = 0; k < n; ++k)
        fat_set(first + k, k == n - 1 ? 0xFFF : first + k + 1);
    *nxt += n;
    for (i = 0; i < nf && !r; ++i)
        r = put_entry(files[i], d + (i + 2) * 32, first, nxt, fo, buf);
    fseek(fo, ((long)g_v.data0 + (long)(first - 2) * g_v.spc) * g_v.ss, SEEK_SET);
    fwrite(d, 1, (size_t)n * g_v.club, fo);
    free(d);
    return r;
}

static int build(char const* out, int nf, char** files)
{
    FILE* fo;
    unsigned char* buf;
    unsigned char sec0[1024];
    unsigned nxt = 2;
    int i, ne = 0;

    if (vol_alloc())
        return 1;
    g_fat[0] = (unsigned char)g_v.media; g_fat[1] = 0xFF; g_fat[2] = 0xFF;
    fo = fopen(out, "wb");
    if (!fo) {
        fprintf(stderr, "cannot create %s\n", out);
        return 1;
    }
    if (write_zero(fo, (long)g_v.total * g_v.ss)) {
        fprintf(stderr, "write error: %s\n", out);
        fclose(fo);
        return 1;
    }
    buf = (unsigned char*)malloc(g_v.club);
    if (!buf) {
        fclose(fo);
        return 1;
    }
    for (i = 0; i < nf; ++ne) {
        int r;
        if (ne >= (int)g_v.rent) {
            fprintf(stderr, "too many files (the root has %u entries)\n", g_v.rent);
            r = 1;
        } else if (strcmp(files[i], "--dir") == 0 && i + 1 < nf) {
            int j = i + 2;
            while (j < nf && strcmp(files[j], "--dir") != 0)
                ++j;
            r = put_dir(files[i + 1], j - i - 2, files + i + 2, g_root + ne * 32, 0, &nxt, fo, buf);
            i = j;
        } else {
            r = put_entry(files[i], g_root + ne * 32, 0, &nxt, fo, buf);
            ++i;
        }
        if (r) {
            free(buf);
            fclose(fo);
            return 1;
        }
    }
    free(buf);
    boot_sector(sec0);
    fseek(fo, 0, SEEK_SET);
    fwrite(sec0, 1, g_v.ss, fo);
    for (i = 0; i < (int)g_v.nfat; ++i) {
        fseek(fo, (long)(g_v.rsv + i * g_v.spf) * g_v.ss, SEEK_SET);
        fwrite(g_fat, 1, (size_t)g_v.spf * g_v.ss, fo);
    }
    fseek(fo, (long)(g_v.rsv + g_v.nfat * g_v.spf) * g_v.ss, SEEK_SET);
    fwrite(g_root, 1, (size_t)g_v.rootsec * g_v.ss, fo);
    fclose(fo);
    printf("%s: %lu x %u bytes (%lu KB), media %02X, %u clusters of %u bytes, FAT %u sect, root %u, %d files\n",
        out, g_v.total, g_v.ss, g_v.total * g_v.ss / 1024, g_v.media, g_v.nclu, g_v.club, g_v.spf, g_v.rent, ne);
    return 0;
}

static int read_volume(char const* img, FILE** pfp)
{
    unsigned char b[64];
    FILE* fp = fopen(img, "rb");
    if (!fp) {
        fprintf(stderr, "cannot open %s\n", img);
        return 1;
    }
    if (fread(b, 1, sizeof(b), fp) != sizeof(b)) {
        fclose(fp);
        return 1;
    }
    g_v.ss = get16(b + 0x0B);
    g_v.spc = b[0x0D];
    g_v.rsv = get16(b + 0x0E);
    g_v.nfat = b[0x10];
    g_v.rent = get16(b + 0x11);
    g_v.total = get16(b + 0x13) ? get16(b + 0x13) : get32(b + 0x20);
    g_v.media = b[0x15];
    g_v.spf = get16(b + 0x16);
    if ((g_v.ss != 256 && g_v.ss != 512 && g_v.ss != 1024) || !g_v.spc || !g_v.nfat || !g_v.spf || !g_v.rent) {
        fprintf(stderr, "no FAT12 volume (BPB) in %s\n", img);
        fclose(fp);
        return 1;
    }
    vol_derive(&g_v);
    if (vol_alloc()) {
        fclose(fp);
        return 1;
    }
    fseek(fp, (long)g_v.rsv * g_v.ss, SEEK_SET);
    if (fread(g_fat, 1, (size_t)g_v.spf * g_v.ss, fp) != (size_t)g_v.spf * g_v.ss) {
        fclose(fp);
        return 1;
    }
    fseek(fp, (long)(g_v.rsv + g_v.nfat * g_v.spf) * g_v.ss, SEEK_SET);
    if (fread(g_root, 1, (size_t)g_v.rootsec * g_v.ss, fp) != (size_t)g_v.rootsec * g_v.ss) {
        fclose(fp);
        return 1;
    }
    *pfp = fp;
    return 0;
}

static int entry_name(unsigned char const* e, char* out)
{
    int i, n = 0;
    if (e[0] == 0xE5 || (e[11] & 0x08))
        return 0;
    for (i = 0; i < 8 && e[i] != ' '; ++i)
        out[n++] = (char)e[i];
    if (e[8] != ' ') {
        out[n++] = '.';
        for (i = 8; i < 11 && e[i] != ' '; ++i)
            out[n++] = (char)e[i];
    }
    out[n] = 0;
    return 1;
}

static int list_image(char const* img)
{
    FILE* fp;
    unsigned i, c, used = 0;
    char name[16];
    if (read_volume(img, &fp))
        return 1;
    fclose(fp);
    printf("%lu x %u bytes, media %02X, %u clusters of %u bytes, root %u\n", g_v.total, g_v.ss, g_v.media, g_v.nclu, g_v.club, g_v.rent);
    for (i = 0; i < g_v.rent && g_root[i * 32]; ++i) {
        unsigned char const* e = g_root + i * 32;
        if (entry_name(e, name))
            printf("%-12s %8lu  cluster %u\n", name, get32(e + 0x1C), get16(e + 0x1A));
    }
    for (c = 2; c < g_v.nclu + 2; ++c)
        if (fat_get(c))
            ++used;
    printf("%u clusters used of %u\n", used, g_v.nclu);
    return 0;
}

static int extract(char const* img, char const* name, char const* out)
{
    FILE* fp;
    FILE* fo;
    unsigned i;
    char nm[16], want[16];
    unsigned char* buf;
    size_t k;
    for (k = 0; name[k] && k < sizeof(want) - 1; ++k)
        want[k] = (char)toupper((unsigned char)name[k]);
    want[k] = 0;
    if (read_volume(img, &fp))
        return 1;
    buf = (unsigned char*)malloc(g_v.club);
    if (!buf) {
        fclose(fp);
        return 1;
    }
    for (i = 0; i < g_v.rent && g_root[i * 32]; ++i) {
        unsigned char const* e = g_root + i * 32;
        unsigned c;
        unsigned long left;
        if (!entry_name(e, nm) || strcmp(nm, want) != 0)
            continue;
        fo = fopen(out, "wb");
        if (!fo) {
            fprintf(stderr, "cannot create %s\n", out);
            free(buf);
            fclose(fp);
            return 1;
        }
        c = get16(e + 0x1A);
        left = get32(e + 0x1C);
        while (c >= 2 && c < FATMAX && left) {
            size_t n = left > g_v.club ? g_v.club : (size_t)left;
            fseek(fp, ((long)g_v.data0 + (long)(c - 2) * g_v.spc) * g_v.ss, SEEK_SET);
            if (fread(buf, 1, n, fp) != n)
                break;
            fwrite(buf, 1, n, fo);
            left -= n;
            c = fat_get(c);
        }
        fclose(fo);
        free(buf);
        fclose(fp);
        printf("%s: %lu bytes\n", out, get32(e + 0x1C));
        return 0;
    }
    free(buf);
    fclose(fp);
    fprintf(stderr, "not found: %s\n", name);
    return 1;
}

static int usage(void)
{
    fputs("usage: mkdwdisk [-s SIZE | -f FMT] [-c CLUSTER] OUT.img [FILE ...]\n"
          "                [--dir NAME FILE ...]\n"
          "                   new FAT12 image, the files in the root (8.3 names),\n"
          "                   the files after --dir NAME in the directory NAME,\n"
          "                   a host folder with all it holds\n"
          "         (none)    30MB (61479 x 512, 8KB clusters): the default of FMDW.SYS\n"
          "         -s SIZE   320K-32M (bytes, K or M), 512-byte sectors,\n"
          "                   clusters as small as FAT12 allows\n"
          "         -f FMT    2d 2dd 2hd 2hc 2d256 2d512 2dd256 2dd512 2hd256 2hd512\n"
          "                   2hd1024 (2hdjp)\n"
          "                   (the size of dskimg -f; always 512-byte sectors:\n"
          "                   a 1024-byte format keeps its layout in 512-byte units,\n"
          "                   a 256-byte one is made as 512)\n"
          "         -c BYTES  the cluster size (a power of 2: 512, 1K ... 32K, not below\n"
          "                   the sector size of -f: 1K ... 32K for 2hd1024)\n"
          "       mkdwdisk -l IMG               list the root directory\n"
          "       mkdwdisk -x IMG NAME OUT      extract a file of the root directory\n", stderr);
    return 1;
}

static unsigned parse_club(char const* s)
{
    char* e;
    unsigned long n = strtoul(s, &e, 10);
    if (*e == 'k' || *e == 'K')
        n *= 1024, ++e;
    return *e ? 0 : (unsigned)n;
}

int main(int argc, char** argv)
{
    int i = 1, r;
    unsigned club = 0;
    set_now();
    if (argc >= 3 && strcmp(argv[1], "-l") == 0)
        return list_image(argv[2]);
    if (argc >= 5 && strcmp(argv[1], "-x") == 0)
        return extract(argv[2], argv[3], argv[4]);
    g_v.ss = 512;
    g_v.spt = 32;
    g_v.heads = 16;
    g_v.media = 0xF8;
    g_v.total = DEFSEC;
    for (; i + 1 < argc && argv[i][0] == '-'; i += 2) {
        if (strcmp(argv[i], "-s") == 0) {
            r = vol_size(argv[i + 1], &g_v);
            if (r == -1)
                return usage();
            if (r)
                return 1;
        } else if (strcmp(argv[i], "-f") == 0) {
            char fmt[16];
            size_t k;
            for (k = 0; argv[i + 1][k] && k < sizeof(fmt) - 1; ++k)
                fmt[k] = (char)tolower((unsigned char)argv[i + 1][k]);
            fmt[k] = 0;
            if (vol_preset(fmt, &g_v)) {
                fprintf(stderr, "unknown format %s\n", argv[i + 1]);
                return usage();
            }
        } else if (strcmp(argv[i], "-c") == 0) {
            club = parse_club(argv[i + 1]);
            if (!club)
                return usage();
        } else {
            return usage();
        }
    }
    if (i >= argc || argv[i][0] == '-')
        return usage();
    if (vol_to512(&g_v, club))
        return 1;
    return build(argv[i], argc - i - 1, argv + i + 1);
}
