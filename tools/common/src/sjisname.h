/* sjisname.h - a Shift-JIS name from a disk image in the host code (Windows: ANSI code page, else UTF-8). */
#ifndef SJISNAME_H
#define SJISNAME_H
#include <stdio.h>
#include <string.h>
#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#else
#include <iconv.h>
#include <errno.h>
#endif

static void sjis_host(char const* s, char* out, size_t sz)
{
    char const* p;
    if (sz == 0) return;
    for (p = s; *p && (unsigned char)*p < 0x80; ++p) {}
    if (*p == 0) { snprintf(out, sz, "%s", s); return; }
#ifdef _WIN32
    {
        wchar_t w[512];
        int n, utf8 = GetACP() == CP_UTF8;
        if (GetACP() != 932 && MultiByteToWideChar(932, 0, s, -1, w, 512) > 0) {
            n = WideCharToMultiByte(CP_ACP, utf8 ? 0 : WC_NO_BEST_FIT_CHARS, w, -1, out, (int)sz, utf8 ? NULL : "_", NULL);
            if (n > 0) return;
        }
        snprintf(out, sz, "%s", s);
    }
#else
    {
        static iconv_t s_cd = (iconv_t)-1;
        static int s_opened;
        char* in = (char*)s;
        char* o = out;
        size_t il = strlen(s), ol = sz - 1;
        if (!s_opened) {
            s_opened = 1;
            s_cd = iconv_open("UTF-8", "CP932");
            if (s_cd == (iconv_t)-1) s_cd = iconv_open("UTF-8", "SHIFT_JIS");
        }
        if (s_cd == (iconv_t)-1) { snprintf(out, sz, "%s", s); return; }
        iconv(s_cd, NULL, NULL, NULL, NULL);
        while (il && iconv(s_cd, &in, &il, &o, &ol) == (size_t)-1) {
            if ((errno != EILSEQ && errno != EINVAL) || ol < 4) break;
            o += sprintf(o, "%%%02X", (unsigned char)*in);
            ol -= 3;
            ++in;
            --il;
        }
        *o = 0;
    }
#endif
}

#endif
