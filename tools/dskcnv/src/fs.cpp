/* fs.cpp - the table of file systems and what they share */
#include <string.h>
#include <algorithm>
#include "fs.h"

FsType const g_fsTypes[] = {
    { "dos",     "msdos fat",          "MS-DOS (FAT12/16/32)",         false, EOL_CRLF, mountDos,     makeDos,     g_dosMedia,     customDos,     0x7FFF0000 },
    { "human",   "human68k h68",       "X68000 Human68k",              false, EOL_CRLF, mountHuman,   makeHuman,   g_humanMedia,   customHuman,   0 },
    { "os9",     "rbf nitros9",        "OS-9 / NitrOS-9 (RBF)",        false, EOL_CR,   mountOs9,     makeOs9,     g_os9Media,     customOs9,     0x7FFF0000 },
    { "flex",    "flex9",              "FLEX",                         true,  EOL_FLEX, mountFlex,    makeFlex,    g_flexMedia,    customFlex,    256 * 252 * 256 },
    { "uniflex", "uf",                 "UniFLEX",                      false, EOL_CR,   mountUniflex, makeUniflex, g_uniflexMedia, customUniflex, 0x10000000 },
    { "fbasic",  "f-basic fb",         "F-BASIC (FM-8, FM-7, FM-11)",  true,  EOL_CRLF, mountFbasic,  makeFbasic,  g_fbasicMedia,  0,             0 },
    { "n88",     "n88basic n88-basic", "N88-BASIC (PC-8801, PC-9801)", true,  EOL_CRLF, mountN88,     makeN88,     g_n88Media,     0,             0 },
    { 0, 0, 0, false, EOL_CRLF, 0, 0, 0, 0, 0 }
};

FsType const* findFsType(std::string const& name)
{
    std::string n = lowerAscii(name);
    for (FsType const* t = g_fsTypes; t->name; ++t)
        if (n == t->name || (" " + std::string(t->alias) + " ").find(" " + n + " ") != std::string::npos) return t;
    return 0;
}

FileSystem* mountDisk(Disk& disk, MountOpt const& opt, FsType const*& type)
{
    std::unique_ptr<FileSystem> best;
    int bestScore = 0;
    FsType const* want = opt.forced() ? findFsType(opt.sys) : 0;
    if (opt.forced() && !want) fail("unknown system: %s", opt.sys.c_str());
    for (FsType const* t = g_fsTypes; t->name; ++t) {
        if (want && t != want) continue;
        int score = 0;
        std::unique_ptr<FileSystem> fs(t->mount(disk, opt, score));
        if (fs.get() && score > bestScore) {
            best = std::move(fs);
            bestScore = score;
            type = t;
        }
    }
    return best.release();
}

Node* Node::add(std::string const& n, bool isDir)
{
    child.push_back(std::unique_ptr<Node>(new Node));
    Node* p = child.back().get();
    p->name = n;
    p->dir = isDir;
    return p;
}

void Damage::sector(Disk const& d, int64_t pos, int flag)
{
    if (flag == SEC_OK) return;
    flags |= flag == SEC_ERROR ? D_SECTOR : D_MISSING;
    if (++bad <= 4) first.push_back(d.where(pos));
}

std::string Damage::text() const
{
    std::string s;
    if (flags & D_SECTOR) s += ", error sector";
    if (flags & D_MISSING) s += ", missing sector";
    if (flags & D_CHAIN) s += strfmt(", broken chain (%ld)", chainAt);
    if (flags & D_LOOP) s += ", chain loop";
    if (flags & D_FAT) s += ", FAT error";
    if (flags & D_DIR) s += ", directory error";
    if (!s.empty()) s = s.substr(2);
    if (bad) {
        s += strfmt(" [%d sectors: ", bad);
        for (size_t i = 0; i < first.size(); ++i) s += (i ? ", " : "") + first[i];
        s += bad > 4 ? ", ...]" : "]";
    }
    return s;
}

std::string NameSet::unique(std::string const& stem, std::string const& ext, size_t stemMax)
{
    std::string s = stem;
    for (int k = 1; !used_.insert(fold_ ? upperAscii(s + ext) : s + ext).second; ++k) {
        std::string t = strfmt("~%d", k);
        if (t.size() > stemMax) fail("too many files with the same name: %s%s", stem.c_str(), ext.c_str());
        s = stem.substr(0, sjisCut(stem, stemMax - t.size())) + t;
    }
    return s;
}

void renamed(MakeOpt const& opt, Node const& n, std::string const& to)
{
    std::string u = sjisToUtf8((uint8_t const*)to.data(), to.size());
    if (!opt.quiet && u != n.name) warn("renamed: %s -> %s", n.name.c_str(), u.c_str());
}

static int hexDigit(int c)
{
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

std::string unescape(std::string const& s)
{
    std::string r;
    for (size_t i = 0; i < s.size(); ++i) {
        int a, b;
        if (s[i] == '%' && i + 2 < s.size() && (a = hexDigit(s[i + 1])) >= 0 && (b = hexDigit(s[i + 2])) >= 0) {
            r += (char)(a * 16 + b);
            i += 2;
        } else {
            r += s[i];
        }
    }
    return r;
}

bool looksText(Bytes const& b)
{
    size_t n = b.size(), lines = 0, high = 0;
    while (n && (b[n - 1] == 0 || b[n - 1] == 0x1A)) --n;
    for (size_t i = 0; i < n; ++i) {
        int c = b[i];
        if (c == '\r' || c == '\n') { ++lines; continue; }
        if (c == '\t' || c == 0x0C || c == 0x1B) continue;
        if (c < 0x20 || c == 0x7F) return false;
        if (c >= 0x80) ++high;
    }
    return n && (lines || n < 80) && high * 10 <= n * 9;
}
