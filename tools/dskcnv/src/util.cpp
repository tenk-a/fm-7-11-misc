/* util.cpp - bytes, text codes, host files */
#define _FILE_OFFSET_BITS 64
#include <errno.h>
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <time.h>
#include <algorithm>
#include <sys/types.h>
#include <sys/stat.h>
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <direct.h>
#include <io.h>
#include <sys/utime.h>
#else
#include <dirent.h>
#include <iconv.h>
#include <unistd.h>
#include <utime.h>
#endif
#include "util.h"

static std::string vstrfmt(char const* fmt, va_list ap)
{
    va_list ap2;
    va_copy(ap2, ap);
    int n = vsnprintf(0, 0, fmt, ap2);
    va_end(ap2);
    std::vector<char> b((size_t)(n < 0 ? 0 : n) + 1);
    vsnprintf(&b[0], b.size(), fmt, ap);
    return std::string(&b[0]);
}

std::string strfmt(char const* fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    std::string s = vstrfmt(fmt, ap);
    va_end(ap);
    return s;
}

void fail(char const* fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    std::string s = vstrfmt(fmt, ap);
    va_end(ap);
    throw Error(s);
}

#ifdef _WIN32
static std::wstring wide(std::string const& s)
{
    int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), 0, 0);
    std::wstring w((size_t)n, L'\0');
    if (n) MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), &w[0], n);
    return w;
}

static std::string narrow(wchar_t const* w, int n, unsigned cp)
{
    int k = n ? WideCharToMultiByte(cp, 0, w, n, 0, 0, 0, 0) : 0;
    std::string s((size_t)k, '\0');
    if (k) WideCharToMultiByte(cp, 0, w, n, &s[0], k, 0, 0);
    return s;
}

static std::string narrow(std::wstring const& w) { return narrow(w.data(), (int)w.size(), CP_UTF8); }
#endif

#ifdef _WIN32
static UINT s_conCp;

static void restoreConsoleCp() { if (s_conCp) SetConsoleOutputCP(s_conCp); }

static BOOL WINAPI consoleBreak(DWORD) { restoreConsoleCp(); return FALSE; }

static void setConsoleUtf8()
{
    s_conCp = GetConsoleOutputCP();
    if (!s_conCp || s_conCp == CP_UTF8) { s_conCp = 0; return; }
    SetConsoleOutputCP(CP_UTF8);
    atexit(restoreConsoleCp);
    SetConsoleCtrlHandler(consoleBreak, TRUE);
}
#endif

static void emit(FILE* fp, std::string const& s)
{
    fwrite(s.data(), 1, s.size(), fp);
}

void hostPuts(FILE* fp, char const* s) { emit(fp, s); }

bool hostJapanese()
{
#ifdef _WIN32
    return PRIMARYLANGID(GetUserDefaultUILanguage()) == LANG_JAPANESE || PRIMARYLANGID(GetUserDefaultLangID()) == LANG_JAPANESE;
#else
    char const* const vars[] = { "LC_ALL", "LC_MESSAGES", "LANG" };
    for (int i = 0; i < 3; ++i) {
        char const* v = getenv(vars[i]);
        if (v && *v) return strncmp(v, "ja", 2) == 0;
    }
    return false;
#endif
}

void out(char const* fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    emit(stdout, vstrfmt(fmt, ap));
    va_end(ap);
}

void warn(char const* fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    fflush(stdout);
    emit(stderr, vstrfmt(fmt, ap) + "\n");
    va_end(ap);
}

static int up(int c) { return c >= 'a' && c <= 'z' ? c - 32 : c; }

int cmpNoCase(std::string const& a, std::string const& b)
{
    size_t n = std::min(a.size(), b.size());
    for (size_t i = 0; i < n; ++i) {
        int d = up((unsigned char)a[i]) - up((unsigned char)b[i]);
        if (d) return d;
    }
    return a.size() == b.size() ? 0 : a.size() < b.size() ? -1 : 1;
}

std::string upperAscii(std::string s)
{
    for (size_t i = 0; i < s.size(); ++i) s[i] = (char)up((unsigned char)s[i]);
    return s;
}

std::string lowerAscii(std::string s)
{
    for (size_t i = 0; i < s.size(); ++i)
        if (s[i] >= 'A' && s[i] <= 'Z') s[i] = (char)(s[i] + 32);
    return s;
}

static size_t basePos(std::string const& path)
{
    size_t p = path.find_last_of("/\\:");
    return p == std::string::npos ? 0 : p + 1;
}

std::string baseName(std::string const& path) { return path.substr(basePos(path)); }

std::string extName(std::string const& path)
{
    size_t p = path.rfind('.');
    return p == std::string::npos || p < basePos(path) ? "" : lowerAscii(path.substr(p + 1));
}

std::string withoutExt(std::string const& path)
{
    size_t p = path.rfind('.');
    return p == std::string::npos || p < basePos(path) ? path : path.substr(0, p);
}

std::string joinPath(std::string const& a, std::string const& b)
{
    if (a.empty()) return b;
    char c = a[a.size() - 1];
    return c == '/' || c == '\\' || c == ':' ? a + b : a + "/" + b;
}

bool sjisLead(int c)  { return (c >= 0x81 && c <= 0x9F) || (c >= 0xE0 && c <= 0xFC); }
bool sjisTrail(int c) { return c >= 0x40 && c <= 0xFC && c != 0x7F; }

static void putUtf8(std::string& s, uint32_t c)
{
    if (c < 0x80) {
        s += (char)c;
    } else if (c < 0x800) {
        s += (char)(0xC0 | c >> 6);
        s += (char)(0x80 | (c & 63));
    } else if (c < 0x10000) {
        s += (char)(0xE0 | c >> 12);
        s += (char)(0x80 | ((c >> 6) & 63));
        s += (char)(0x80 | (c & 63));
    } else {
        s += (char)(0xF0 | c >> 18);
        s += (char)(0x80 | ((c >> 12) & 63));
        s += (char)(0x80 | ((c >> 6) & 63));
        s += (char)(0x80 | (c & 63));
    }
}

static uint32_t getUtf8(std::string const& s, size_t& i)
{
    unsigned c = (unsigned char)s[i++];
    int n = c >= 0xF0 ? 3 : c >= 0xE0 ? 2 : c >= 0xC0 ? 1 : 0;
    if (!n) return c;
    c &= 0x3Fu >> n;
    while (n-- && i < s.size() && ((unsigned char)s[i] & 0xC0) == 0x80) c = c << 6 | ((unsigned char)s[i++] & 63);
    return c;
}

#ifndef _WIN32
static bool iconvOne(char const* to, char const* from, char const* in, size_t n, std::string& res)
{
    static iconv_t cd[2] = { (iconv_t)-1, (iconv_t)-1 };
    int k = !strcmp(to, "UTF-8");
    char buf[16];
    char *ip = const_cast<char*>(in), *op = buf;
    size_t ol = sizeof buf;
    if (cd[k] == (iconv_t)-1) cd[k] = iconv_open(to, from);
    if (cd[k] == (iconv_t)-1) return false;
    iconv(cd[k], 0, 0, 0, 0);
    if (iconv(cd[k], &ip, &n, &op, &ol) == (size_t)-1 || n) return false;
    res.assign(buf, (size_t)(op - buf));
    return true;
}
#endif

static bool pairToUtf8(uint8_t const* p, std::string& res)
{
#ifdef _WIN32
    wchar_t w[4];
    int n = MultiByteToWideChar(932, MB_ERR_INVALID_CHARS, (char const*)p, 2, w, 4);
    if (n <= 0) return false;
    res = narrow(w, n, CP_UTF8);
    return true;
#else
    return iconvOne("UTF-8", "CP932", (char const*)p, 2, res);
#endif
}

std::string sjisToUtf8(uint8_t const* p, size_t n, bool kanji)
{
    std::string s, t;
    for (size_t i = 0; i < n; ++i) {
        int c = p[i];
        if (kanji && sjisLead(c) && i + 1 < n && sjisTrail(p[i + 1]) && pairToUtf8(p + i, t)) {
            s += t;
            ++i;
        } else if (c >= 0xA1 && c <= 0xDF) {
            putUtf8(s, 0xFF61u + (uint32_t)(c - 0xA1));
        } else if (c >= 0x20 && c < 0x7F) {
            s += (char)c;
        } else {
            s += strfmt("%%%02X", c);
        }
    }
    return s;
}

std::string utf8ToSjis(std::string const& s, bool* lost)
{
    std::string r;
    for (size_t i = 0; i < s.size();) {
        size_t at = i;
        uint32_t c = getUtf8(s, i);
        if (c < 0x80) { r += (char)c; continue; }
        if (c >= 0xFF61 && c <= 0xFF9F) { r += (char)(c - 0xFF61 + 0xA1); continue; }
        std::string one = s.substr(at, i - at), t;
        bool ok;
#ifdef _WIN32
        std::wstring w = wide(one);
        char b[8];
        BOOL bad = FALSE;
        int n = WideCharToMultiByte(932, WC_NO_BEST_FIT_CHARS, w.data(), (int)w.size(), b, 8, "_", &bad);
        ok = n > 0 && !bad;
        if (ok) t.assign(b, (size_t)n);
#else
        ok = iconvOne("CP932", "UTF-8", one.data(), one.size(), t);
#endif
        if (ok) {
            r += t;
        } else {
            r += '_';
            if (lost) *lost = true;
        }
    }
    return r;
}

std::string utf16ToUtf8(uint16_t const* p, size_t n)
{
    std::string s;
    for (size_t i = 0; i < n && p[i]; ++i) {
        uint32_t c = p[i];
        if (c >= 0xD800 && c < 0xDC00 && i + 1 < n && p[i + 1] >= 0xDC00 && p[i + 1] < 0xE000)
            c = 0x10000 + ((c - 0xD800) << 10) + (p[++i] - 0xDC00u);
        putUtf8(s, c);
    }
    return s;
}

std::vector<uint16_t> utf8ToUtf16(std::string const& s)
{
    std::vector<uint16_t> r;
    for (size_t i = 0; i < s.size();) {
        uint32_t c = getUtf8(s, i);
        if (c >= 0x10000) {
            c -= 0x10000;
            r.push_back((uint16_t)(0xD800 + (c >> 10)));
            c = 0xDC00 + (c & 0x3FF);
        }
        r.push_back((uint16_t)c);
    }
    return r;
}

size_t sjisCut(std::string const& s, size_t n)
{
    size_t i = 0;
    while (i < s.size()) {
        size_t w = sjisLead((unsigned char)s[i]) && i + 1 < s.size() ? 2 : 1;
        if (i + w > n) break;
        i += w;
    }
    return i;
}

bool Stamp::valid() const
{
    return year >= 1970 && mon >= 1 && mon <= 12 && day >= 1 && day <= 31 && hour >= 0 && hour < 24 && min >= 0 && min < 60;
}

std::string Stamp::text() const
{
    if (!valid()) return "----------------";
    return strfmt("%04d-%02d-%02d %02d:%02d", year, mon, day, hour, min);
}

int64_t Stamp::unixTime() const
{
    struct tm t;
    memset(&t, 0, sizeof t);
    t.tm_year = year - 1900;
    t.tm_mon = mon - 1;
    t.tm_mday = day;
    t.tm_hour = hour;
    t.tm_min = min;
    t.tm_sec = sec > 59 ? 59 : sec;
    t.tm_isdst = -1;
    return (int64_t)mktime(&t);
}

Stamp Stamp::fromUnix(int64_t v)
{
    time_t t = (time_t)v;
    struct tm* m = localtime(&t);
    Stamp s;
    if (!m) return s;
    s.year = m->tm_year + 1900;
    s.mon = m->tm_mon + 1;
    s.day = m->tm_mday;
    s.hour = m->tm_hour;
    s.min = m->tm_min;
    s.sec = m->tm_sec;
    return s;
}

Stamp Stamp::now() { return fromUnix((int64_t)time(0)); }

FILE* hostOpen(std::string const& path, char const* mode)
{
#ifdef _WIN32
    return _wfopen(wide(path).c_str(), wide(mode).c_str());
#else
    return fopen(path.c_str(), mode);
#endif
}

bool hostRead(std::string const& path, Bytes& data)
{
    FILE* fp = hostOpen(path, "rb");
    size_t n = 0, got;
    if (!fp) return false;
    data.clear();
    do {
        if (data.size() < n + 0x10000) data.resize(data.size() * 2 + 0x10000);
        got = fread(&data[n], 1, data.size() - n, fp);
        n += got;
    } while (got);
    bool ok = !ferror(fp);
    fclose(fp);
    data.resize(n);
    return ok;
}

void hostWrite(std::string const& path, Bytes const& data)
{
    FILE* fp = hostOpen(path, "wb");
    if (!fp) fail("can't write: %s", path.c_str());
    bool ok = data.empty() || fwrite(&data[0], 1, data.size(), fp) == data.size();
    if (fclose(fp)) ok = false;
    if (!ok) fail("write error: %s", path.c_str());
}

#ifdef _WIN32
typedef struct _stat64 HostStat;
static bool hostStat(std::string const& p, HostStat& st)
{
    std::string q = p;
    while (q.size() > 1 && (q[q.size() - 1] == '/' || q[q.size() - 1] == '\\') && q[q.size() - 2] != ':') q.erase(q.size() - 1);
    return _wstat64(wide(q).c_str(), &st) == 0;
}
#else
typedef struct stat HostStat;
static bool hostStat(std::string const& p, HostStat& st) { return stat(p.c_str(), &st) == 0; }
#endif

bool hostExists(std::string const& path)
{
    HostStat st;
    return hostStat(path, st);
}

bool hostIsDir(std::string const& path)
{
    HostStat st;
    return hostStat(path, st) && (st.st_mode & S_IFMT) == S_IFDIR;
}

void hostMkdirs(std::string const& path)
{
    for (size_t i = 1; i <= path.size(); ++i) {
        if (i < path.size() && path[i] != '/' && path[i] != '\\') continue;
        std::string d = path.substr(0, i);
        if (d.empty() || d[d.size() - 1] == ':' || hostIsDir(d)) continue;
#ifdef _WIN32
        if (_wmkdir(wide(d).c_str())) fail("can't make the directory: %s", d.c_str());
#else
        if (mkdir(d.c_str(), 0777)) fail("can't make the directory: %s", d.c_str());
#endif
    }
}

Stamp hostTime(std::string const& path)
{
    HostStat st;
    return hostStat(path, st) ? Stamp::fromUnix((int64_t)st.st_mtime) : Stamp();
}

void hostSetTime(std::string const& path, Stamp const& s)
{
    if (!s.valid()) return;
    int64_t t = s.unixTime();
    if (t < 0) return;
#ifdef _WIN32
    struct __utimbuf64 u;
    u.actime = u.modtime = t;
    _wutime64(wide(path).c_str(), &u);
#else
    struct utimbuf u;
    u.actime = u.modtime = (time_t)t;
    utime(path.c_str(), &u);
#endif
}

static bool lessEntry(HostEntry const& a, HostEntry const& b)
{
    int d = cmpNoCase(a.name, b.name);
    return d ? d < 0 : a.name < b.name;
}

std::vector<HostEntry> hostList(std::string const& dir)
{
    std::vector<HostEntry> r;
#ifdef _WIN32
    WIN32_FIND_DATAW fd;
    HANDLE h = FindFirstFileW(wide(joinPath(dir, "*")).c_str(), &fd);
    if (h == INVALID_HANDLE_VALUE) fail("can't read the directory: %s", dir.c_str());
    do {
        HostEntry e;
        e.name = narrow(fd.cFileName);
        e.dir = (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0;
        if (e.name != "." && e.name != "..") r.push_back(e);
    } while (FindNextFileW(h, &fd));
    FindClose(h);
#else
    DIR* d = opendir(dir.c_str());
    if (!d) fail("can't read the directory: %s", dir.c_str());
    while (struct dirent* p = readdir(d)) {
        HostEntry e;
        e.name = p->d_name;
        if (e.name == "." || e.name == "..") continue;
        e.dir = hostIsDir(joinPath(dir, e.name));
        r.push_back(e);
    }
    closedir(d);
#endif
    std::sort(r.begin(), r.end(), lessEntry);
    return r;
}

std::vector<std::string> hostGlob(std::string const& pattern)
{
    std::vector<std::string> r;
#ifdef _WIN32
    if (pattern.find_first_of("*?") != std::string::npos) {
        std::string dir = pattern.substr(0, basePos(pattern));
        WIN32_FIND_DATAW fd;
        HANDLE h = FindFirstFileW(wide(pattern).c_str(), &fd);
        if (h == INVALID_HANDLE_VALUE) return r;
        do {
            std::string n = narrow(fd.cFileName);
            if (n != "." && n != "..") r.push_back(dir + n);
        } while (FindNextFileW(h, &fd));
        FindClose(h);
        std::sort(r.begin(), r.end());
        return r;
    }
#endif
    r.push_back(pattern);
    return r;
}

std::string hostFileName(std::string const& name)
{
    static char const* const dev[] = { "CON", "PRN", "AUX", "NUL" };
    std::string s;
    for (size_t i = 0; i < name.size(); ++i) {
        unsigned c = (unsigned char)name[i];
        if (c < 0x20 || c == 0x7F || strchr("\\/:*?\"<>|", (int)c)) s += strfmt("%%%02X", c);
        else s += (char)c;
    }
    std::string stem = s.substr(0, s.find('.'));
    bool hit = s.empty();
    for (int i = 0; i < 4; ++i)
        if (!cmpNoCase(stem, dev[i])) hit = true;
    if (stem.size() == 4 && stem[3] >= '1' && stem[3] <= '9' && (!cmpNoCase(stem.substr(0, 3), "COM") || !cmpNoCase(stem.substr(0, 3), "LPT"))) hit = true;
    if (hit) s = "_" + s;
    char last = s[s.size() - 1];
    if (last == '.' || last == ' ') s = s.substr(0, s.size() - 1) + strfmt("%%%02X", last);
    return s;
}

static bool validUtf8(std::string const& s)
{
    for (size_t i = 0; i < s.size();) {
        unsigned c = (unsigned char)s[i];
        int k = c < 0x80 ? 0 : (c & 0xE0) == 0xC0 ? 1 : (c & 0xF0) == 0xE0 ? 2 : (c & 0xF8) == 0xF0 ? 3 : -1;
        if (k < 0 || (k && i + k >= s.size())) return false;
        for (int j = 1; j <= k; ++j)
            if (((unsigned char)s[i + j] & 0xC0) != 0x80) return false;
        i += (size_t)k + 1;
    }
    return true;
}

static std::string textOf(Bytes const& d)
{
    std::string s(d.begin(), d.end());
    if (s.compare(0, 3, "\xEF\xBB\xBF") == 0) s.erase(0, 3);
#ifdef _WIN32
    if (!validUtf8(s)) {
        unsigned cp = 0;
        if (!GetLocaleInfoW(LOCALE_USER_DEFAULT, LOCALE_IDEFAULTANSICODEPAGE | LOCALE_RETURN_NUMBER, (LPWSTR)&cp, sizeof cp / sizeof(wchar_t)) || cp == CP_UTF8) cp = 932;
        int n = MultiByteToWideChar(cp, 0, s.data(), (int)s.size(), 0, 0);
        std::wstring w((size_t)n, L'\0');
        if (n) MultiByteToWideChar(cp, 0, s.data(), (int)s.size(), &w[0], n);
        s = narrow(w);
    }
#else
    (void)validUtf8;
#endif
    return s;
}

static std::string exePath(char const* argv0)
{
#ifdef _WIN32
    wchar_t w[MAX_PATH * 2];
    DWORD n = GetModuleFileNameW(0, w, MAX_PATH * 2);
    (void)argv0;
    return n ? narrow(std::wstring(w, n)) : std::string();
#else
    char b[4096];
    ssize_t n = readlink("/proc/self/exe", b, sizeof b - 1);
    if (n > 0) return std::string(b, (size_t)n);
    return argv0 ? argv0 : "";
#endif
}

struct Presets {
    std::string                                       path;
    bool                                              loaded;
    std::vector<std::pair<std::string, std::string> > sets;
    Presets() : loaded(false) {}
};

static Presets s_presets;
static std::string s_argv0;

static void loadPresets()
{
    Presets& p = s_presets;
    if (p.loaded) return;
    p.loaded = true;
    std::string e = exePath(s_argv0.c_str());
    size_t sl = e.find_last_of("/\\");
    size_t dot = e.find('.', sl == std::string::npos ? 0 : sl + 1);
    p.path = (dot == std::string::npos ? e : e.substr(0, dot)) + ".ini";
    Bytes d;
    if (!hostRead(p.path, d)) return;
    std::string s = textOf(d);
    size_t i = 0;
    while (i < s.size()) {
        size_t j = s.find('\n', i);
        if (j == std::string::npos) j = s.size();
        std::string l = s.substr(i, j - i);
        i = j + 1;
        size_t b = l.find_first_not_of(" \t\r");
        if (b == std::string::npos || l[b] == ';' || l[b] == '#') continue;
        if (l[b] == '[') {
            size_t c = l.find(']', b);
            if (c == std::string::npos) fail("%s: no ']': %s", p.path.c_str(), l.c_str());
            p.sets.push_back(std::make_pair(l.substr(b + 1, c - b - 1), std::string()));
        } else if (p.sets.empty()) {
            fail("%s: a line before the first [NAME]: %s", p.path.c_str(), l.c_str());
        } else {
            p.sets.back().second += l + "\n";
        }
    }
}

static void listPresets()
{
    loadPresets();
    if (s_presets.sets.empty()) fail("no option sets: %s", s_presets.path.c_str());
    out("%s\n", s_presets.path.c_str());
    for (size_t i = 0; i < s_presets.sets.size(); ++i) {
        std::string v = s_presets.sets[i].second;
        for (size_t k = 0; k < v.size(); ++k)
            if (v[k] == '\n' || v[k] == '\r' || v[k] == '\t') v[k] = ' ';
        size_t b = v.find_first_not_of(' '), z = v.find_last_not_of(' ');
        out("  :%-16s %s\n", s_presets.sets[i].first.c_str(), b == std::string::npos ? "" : v.substr(b, z - b + 1).c_str());
    }
    exit(0);
}

static void expandArg(std::string const& a, std::vector<std::string>& r, int depth);

static void expandText(std::string const& s, std::vector<std::string>& r, int depth)
{
    size_t i = 0;
    while (i < s.size()) {
        while (i < s.size() && isspace((unsigned char)s[i])) ++i;
        if (i >= s.size()) break;
        if (s[i] == '#') {
            while (i < s.size() && s[i] != '\n') ++i;
            continue;
        }
        std::string t;
        bool q = false;
        while (i < s.size() && (q || !isspace((unsigned char)s[i]))) {
            if (s[i] == '"') q = !q;
            else t += s[i];
            ++i;
        }
        expandArg(t, r, depth + 1);
    }
}

static void expandArg(std::string const& a, std::vector<std::string>& r, int depth)
{
    if (a.size() >= 2 && a[0] == ':') {
        if (depth > 8) fail("option sets nested too deep: %s", a.c_str());
        loadPresets();
        for (size_t i = 0; i < s_presets.sets.size(); ++i)
            if (s_presets.sets[i].first == a.substr(1)) { expandText(s_presets.sets[i].second, r, depth); return; }
        fail("no option set %s in %s (dskcnv : lists them)", a.c_str(), s_presets.path.c_str());
    }
    if (a.size() < 2 || a[0] != '@') { r.push_back(a); return; }
    if (depth > 8) fail("response files nested too deep: %s", a.c_str());
    Bytes d;
    if (!hostRead(a.substr(1), d)) fail("cannot read response file: %s", a.c_str() + 1);
    expandText(textOf(d), r, depth);
}

std::vector<std::string> hostArgs(int argc, char** argv)
{
    std::vector<std::string> a, r;
    if (argc > 0 && argv[0]) s_argv0 = argv[0];
#ifdef _WIN32
    int n = 0;
    setConsoleUtf8();
    LPWSTR* w = CommandLineToArgvW(GetCommandLineW(), &n);
    (void)argc;
    (void)argv;
    for (int i = 1; i < n; ++i) a.push_back(narrow(w[i]));
    LocalFree(w);
#else
    for (int i = 1; i < argc; ++i) a.push_back(argv[i]);
#endif
    if (a.size() == 1 && a[0] == ":") listPresets();
    for (size_t i = 0; i < a.size(); ++i) expandArg(a[i], r, 0);
    return r;
}
