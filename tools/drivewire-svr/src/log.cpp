// log.cpp: leveled log to stderr and an optional file, hex dump
// SPDX-License-Identifier: BSL-1.0
#include "log.h"

#include <cstdarg>
#include <cstdio>
#include <ctime>

static int   s_level = 0;
static FILE* s_fp    = nullptr;

void log_level(int level) { s_level = level; }

int log_level() { return s_level; }

bool log_file(char const* path)
{
    log_close();
    s_fp = std::fopen(path, "a");
    if (s_fp != nullptr)
        std::setvbuf(s_fp, nullptr, _IOLBF, 4096);
    return s_fp != nullptr;
}

void log_close()
{
    if (s_fp != nullptr)
        std::fclose(s_fp);
    s_fp = nullptr;
}

static void put_line(int level, char const* s)
{
    if (level <= s_level) {
        std::fputs(s, stderr);
        std::fputc('\n', stderr);
    }
    if (s_fp != nullptr) {
        char ts[24];
        std::time_t t = std::time(nullptr);
        std::strftime(ts, sizeof ts, "%Y-%m-%d %H:%M:%S", std::localtime(&t));
        std::fprintf(s_fp, "%s %s\n", ts, s);
    }
}

void log_printf(int level, char const* fmt, ...)
{
    if (level > s_level && s_fp == nullptr)
        return;
    char buf[512];
    va_list ap;
    va_start(ap, fmt);
    std::vsnprintf(buf, sizeof buf, fmt, ap);
    va_end(ap);
    put_line(level, buf);
}

void log_hex(int level, char const* tag, uint8_t const* p, int n)
{
    if (level > s_level && s_fp == nullptr)
        return;
    static char const hx[] = "0123456789ABCDEF";
    char buf[16 + 3 * 32 + 1];
    int  i = 0;
    while (i < n) {
        int k = std::snprintf(buf, sizeof buf, "%s", tag);
        if (k > 15)
            k = 15;
        for (int j = 0; j < 32 && i < n; ++j, ++i) {
            buf[k++] = ' ';
            buf[k++] = hx[p[i] >> 4];
            buf[k++] = hx[p[i] & 15];
        }
        buf[k] = '\0';
        put_line(level, buf);
    }
}
