/* util.h - bytes, text codes, host files */
#ifndef DSKCNV_UTIL_H
#define DSKCNV_UTIL_H
#include <stdint.h>
#include <stdio.h>
#include <stdexcept>
#include <string>
#include <vector>

typedef std::vector<uint8_t> Bytes;

struct Error : std::runtime_error {
    explicit Error(std::string const& s) : std::runtime_error(s) {}
};

#ifdef __GNUC__
#define PRINTF_LIKE __attribute__((format(printf, 1, 2)))
#else
#define PRINTF_LIKE
#endif
std::string strfmt(char const* fmt, ...) PRINTF_LIKE;
void fail(char const* fmt, ...) PRINTF_LIKE;
void out(char const* fmt, ...) PRINTF_LIKE;
void warn(char const* fmt, ...) PRINTF_LIKE;
void hostPuts(FILE* fp, char const* s);
bool hostJapanese();

inline unsigned le16(uint8_t const* p) { return p[0] | (unsigned)p[1] << 8; }
inline uint32_t le32(uint8_t const* p) { return le16(p) | (uint32_t)le16(p + 2) << 16; }
inline unsigned be16(uint8_t const* p) { return (unsigned)p[0] << 8 | p[1]; }
inline uint32_t be24(uint8_t const* p) { return (uint32_t)p[0] << 16 | be16(p + 1); }
inline uint32_t be32(uint8_t const* p) { return (uint32_t)be16(p) << 16 | be16(p + 2); }
inline void putLe16(uint8_t* p, unsigned v) { p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); }
inline void putLe32(uint8_t* p, uint32_t v) { putLe16(p, v & 0xFFFF); putLe16(p + 2, v >> 16); }
inline void putBe16(uint8_t* p, unsigned v) { p[0] = (uint8_t)(v >> 8); p[1] = (uint8_t)v; }
inline void putBe24(uint8_t* p, uint32_t v) { p[0] = (uint8_t)(v >> 16); putBe16(p + 1, v & 0xFFFF); }
inline void putBe32(uint8_t* p, uint32_t v) { putBe16(p, v >> 16); putBe16(p + 2, v & 0xFFFF); }
inline bool isPow2(uint32_t v) { return v && !(v & (v - 1)); }

int  cmpNoCase(std::string const& a, std::string const& b);
std::string upperAscii(std::string s);
std::string lowerAscii(std::string s);
std::string baseName(std::string const& path);
std::string extName(std::string const& path);
std::string withoutExt(std::string const& path);
std::string joinPath(std::string const& a, std::string const& b);

bool sjisLead(int c);
bool sjisTrail(int c);
std::string sjisToUtf8(uint8_t const* p, size_t n, bool kanji = true);
std::string utf8ToSjis(std::string const& s, bool* lost = 0);
std::string utf16ToUtf8(uint16_t const* p, size_t n);
std::vector<uint16_t> utf8ToUtf16(std::string const& s);
size_t sjisCut(std::string const& s, size_t n);

struct Stamp {
    int year, mon, day, hour, min, sec;
    Stamp() : year(0), mon(0), day(0), hour(0), min(0), sec(0) {}
    bool valid() const;
    std::string text() const;
    int64_t unixTime() const;
    static Stamp fromUnix(int64_t t);
    static Stamp now();
};

struct HostEntry {
    std::string name;
    bool        dir;
};

FILE* hostOpen(std::string const& path, char const* mode);
bool  hostRead(std::string const& path, Bytes& data);
void  hostWrite(std::string const& path, Bytes const& data);
bool  hostExists(std::string const& path);
bool  hostIsDir(std::string const& path);
void  hostMkdirs(std::string const& path);
Stamp hostTime(std::string const& path);
void  hostSetTime(std::string const& path, Stamp const& t);
std::vector<HostEntry>   hostList(std::string const& dir);
std::vector<std::string> hostGlob(std::string const& pattern);
std::string hostFileName(std::string const& name);
std::vector<std::string> hostArgs(int argc, char** argv);

#endif
