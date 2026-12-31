/* fs_basic.cpp - the disks of F-BASIC and N88-BASIC */
#include <string.h>
#include <algorithm>
#include "fs.h"

enum { SEC = 256, R_MAX = 32 };

struct BasicLayout {
    char const* media;
    bool        fb;
    int         heads, spt, spc, trk, fat1, nfat, dir1, dirn, base, nclu;
};

static BasicLayout const s_layout[] = {
    { "2D",  true,  2, 16,  8,  2,  1, 1, 4, 29, 4, 152 },
    { "2DD", true,  2, 16, 16,  2,  1, 1, 4, 29, 4, 156 },
    { "2HD", true,  2, 26, 26,  1,  1, 1, 4, 23, 2, 152 },
    { "1D",  false, 1, 16,  8, 18, 14, 3, 1, 12, 0,  80 },
    { "2D",  false, 2, 16,  8, 37, 14, 3, 1, 12, 0, 160 },
    { "2DD", false, 2, 16, 16, 80, 14, 3, 1, 12, 0, 160 },
    { "2HD", false, 2, 26, 26, 70, 24, 3, 1, 22, 0, 154 }
};
enum { N_LAYOUT = sizeof s_layout / sizeof s_layout[0] };

static int word(bool fb, uint8_t const* p) { return (int)(fb ? be16(p) : le16(p)); }

static long basicByLength(uint8_t const* b, long n, long p)
{
    while (p + 2 <= n) {
        int w = (int)le16(b + p);
        if (!w) return p + 2;
        if (w < 5) return -1;
        p += w;
    }
    return -1;
}

static long basicByLink(bool fb, uint8_t const* b, long n, long p0)
{
    if (p0 + 2 > n) return -1;
    for (long z = p0 + 5; z <= p0 + 300 && z < n; ++z) {
        int link = word(fb, b + p0);
        long p = z;
        while (p + 2 <= n && !b[p - 1]) {
            int w = word(fb, b + p);
            if (!w) {
                if (p + 2 > n - SEC) return p + 2;
                break;
            }
            if (w <= link) break;
            p += w - link;
            link = w;
        }
    }
    return -1;
}

static long endByTail(uint8_t const* b, long n, bool any)
{
    long p = n;
    uint8_t pad = b[n - 1];
    if (pad == 0 || pad == 0xFF)
        while (p > n - SEC && p > 0 && b[p - 1] == pad) --p;
    if (p <= 0 || p <= n - SEC || b[p - 1] != 0x1A) return -1;
    --p;
    return any || (p >= 2 && !b[p - 1] && !b[p - 2]) ? p : -1;
}

static long machineEnd(bool fb, uint8_t const* b, long n)
{
    if (!fb) return n < 4 || le16(b + 2) < le16(b) ? -1 : (long)le16(b + 2) - (long)le16(b) + 4;
    long p = 0;
    while (p + 5 <= n && !b[p]) p += 5 + (long)be16(b + p + 1);
    return p + 5 <= n && b[p] == 0xFF ? p + 5 : -1;
}

static long programEnd(bool fb, uint8_t const* b, long n)
{
    long p = fb ? 3 : b[0] == 0xFF ? 1 : 0, len = -1;
    if (!fb) len = basicByLength(b, n, p);
    return len > n - SEC ? len : basicByLink(fb, b, n, p);
}

class BasicFs : public FileSystem {
public:
    explicit BasicFs(Disk& d) : FileSystem(d), l_(s_layout[0]), kanji_(false), whole_(false), fatBad_(true), fatDiff_(0) { memset(fat_, 0, sizeof fat_); }
    void info();
    void scan(Node& root);
    void read(Node& n, Bytes& data);
    Geo  geometry() const { return g_; }
    bool mount(MountOpt const& opt, bool fb, int& score);

private:
    struct Files { int bad, missing; bool ended; };
    int64_t pos(int t, int r) const { return t < 0 || t >= g_.tracks() || r < 1 || r > g_.secs(t) ? -1 : g_.trackPos(t) + (int64_t)(r - 1) * g_.size(t); }
    int     sector(int t, int r, uint8_t* b) const;
    bool    loadFat();
    int     fat(int c) const { int i = c + (l_.fb ? 5 : 0); return i < SEC ? fat_[i] : 0xFF; }
    int     used(int v) const { return l_.fb ? (v == 0xFD ? 0 : v - 0xC0 + 1) : v - 0xC0; }
    bool    isLast(int v) const { return v >= 0xC0 && v < 0xFE && used(v) <= l_.spc; }
    void    chain(int first, Bytes& data, Damage& dm) const;
    long    fileLen(Node const& n, Bytes const& b) const;
    Files   list(Node& root);
    std::string name(uint8_t const* p, size_t n) const;
    int     rate();
    void    attempt(BasicLayout l, int bonus, MountOpt const& opt, int& best, BasicLayout& hit);

    Geo         g_;
    BasicLayout l_;
    bool        kanji_, whole_, fatBad_;
    int         fatDiff_;
    uint8_t     fat_[SEC];
};

int BasicFs::sector(int t, int r, uint8_t* b) const
{
    int64_t p = pos(t, r);
    memset(b, 0, SEC);
    return p < 0 ? (int)SEC_MISSING : disk_.read(p, b, (size_t)std::min<int>(SEC, g_.size(t)));
}

bool BasicFs::loadFat()
{
    int got = 0;
    fatDiff_ = 0;
    for (int i = 0; i < l_.nfat; ++i) {
        uint8_t b[SEC];
        int f = sector(l_.trk, l_.fat1 + i, b);
        if (f == SEC_MISSING) continue;
        if (got == 2) {
            fatDiff_ += f == SEC_OK && memcmp(fat_, b, SEC);
        } else if (!got || f == SEC_OK) {
            memcpy(fat_, b, SEC);
            got = f == SEC_OK ? 2 : 1;
        }
    }
    fatBad_ = got != 2;
    return got != 0;
}

void BasicFs::chain(int first, Bytes& data, Damage& dm) const
{
    std::vector<bool> seen(256, false);
    data.clear();
    for (int c = first;;) {
        if (c >= l_.nclu) { dm.chain(c); break; }
        if (seen[(size_t)c]) { dm.flags |= D_LOOP; break; }
        seen[(size_t)c] = true;
        int v = fat(c), n = l_.spc;
        if (v >= l_.nclu) {
            if (!isLast(v)) { dm.chain(c); break; }
            n = used(v);
        }
        for (int i = 0; i < n; ++i) {
            int k = c * l_.spc + i, t = l_.base + k / l_.spt, r = k % l_.spt + 1;
            uint8_t b[SEC];
            int f = sector(t, r, b);
            dm.sector(disk_, pos(t, r), f);
            data.insert(data.end(), b, b + SEC);
        }
        if (v >= l_.nclu) break;
        c = v;
    }
}

long BasicFs::fileLen(Node const& n, Bytes const& d) const
{
    long len = -1, max = (long)d.size();
    if (!max) return 0;
    uint8_t const* b = &d[0];
    switch (n.kind) { case KIND_MACHINE:
        len = machineEnd(l_.fb, b, max);
    break; case KIND_BASIC:
        if (!(n.attr & AT_ENCODED)) len = programEnd(l_.fb, b, max);
        if (len <= max - SEC) len = endByTail(b, max, (n.attr & AT_ENCODED) != 0);
    break; case KIND_ASCII:
        for (len = 0; len < max && b[len] && b[len] != 0x1A; ++len) {}
        if (len == max || b[len] != 0x1A) len = -1;
        if (len <= max - SEC && l_.fb) len = endByTail(b, max, true);
    break; default:
    break; }
    return len > max - SEC && len <= max ? len : -1;
}

std::string BasicFs::name(uint8_t const* p, size_t n) const
{
    while (n && p[n - 1] == ' ') --n;
    std::string s = sjisToUtf8(p, n, kanji_), r;
    for (size_t i = 0; i < s.size(); ++i) {
        if (s[i] == '/' || s[i] == '\\') r += strfmt("%%%02X", s[i]);
        else r += s[i];
    }
    return r;
}

BasicFs::Files BasicFs::list(Node& root)
{
    Files r = { 0, 0, false };
    int esz = l_.fb ? 32 : 16;
    for (int i = l_.dir1 - 1; i < l_.dir1 - 1 + l_.dirn && !r.ended; ++i) {
        uint8_t b[SEC];
        int t = l_.trk + i / l_.spt, s = i % l_.spt + 1, f = sector(t, s, b);
        r.missing += f != SEC_OK;
        if (f == SEC_MISSING) continue;
        for (int k = 0; k < SEC && !r.ended; k += esz) {
            uint8_t const* e = b + k;
            bool ok = true;
            if (e[0] == 0xFF && f == SEC_OK) r.ended = true;
            if (e[0] == 0 || e[0] == 0xFF) continue;
            for (int j = 0; j < (l_.fb ? 8 : 9); ++j) ok = ok && e[j] >= 0x20 && e[j] != 0x7F;
            if (l_.fb) ok = ok && e[11] <= 2 && (!e[12] || e[12] == 0xFF) && (!e[13] || e[13] == 0xFF);
            else ok = ok && !(e[9] & 0x0E);
            if (!ok) { ++r.bad; continue; }
            Node* n;
            if (l_.fb) {
                n = root.add(name(e, 8), false);
                n->kind = e[13] ? KIND_RANDOM : e[11] == 2 ? KIND_MACHINE : e[12] ? KIND_ASCII : e[11] == 1 ? KIND_DATA : KIND_BASIC;
                n->key = e[14];
            } else {
                std::string x = name(e + 6, 3);
                n = root.add(name(e, 6) + (x.empty() ? "" : "." + x), false);
                n->kind = e[9] & 0x01 ? KIND_MACHINE : e[9] & 0x80 ? KIND_BASIC : KIND_ASCII;
                n->attr = (e[9] & 0x10 ? AT_RO : 0) | (e[9] & 0x20 ? AT_ENCODED : 0) | (e[9] & 0x40 ? AT_VERIFY : 0);
                n->key = e[10];
            }
            static char const* const kinds[] = { "", "ASCII", "BASIC", "machine", "data", "random" };
            n->note = kinds[n->kind];
            if (n->attr & AT_RO) n->note += " protected";
            if (n->attr & AT_ENCODED) n->note += " encoded";
            if (n->attr & AT_VERIFY) n->note += " verify";
            if (f != SEC_OK) n->damage.flags |= D_DIR;
            n->key2 = (uint32_t)f;
        }
    }
    return r;
}

void BasicFs::scan(Node& root)
{
    Files f = list(root);
    if (f.missing || f.bad) root.damage.flags |= D_DIR;
    if (f.missing) warn("warning: %d directory sectors are missing or error sectors", f.missing);
    if (f.bad) warn("warning: %d broken directory entries", f.bad);
    if (fatDiff_) warn("warning: the FAT copies differ");
}

void BasicFs::read(Node& n, Bytes& data)
{
    n.damage = Damage();
    chain((int)n.key, data, n.damage);
    if (n.key2) n.damage.flags |= D_DIR;
    if (fatBad_) n.damage.flags |= D_FAT;
    long len = whole_ ? -1 : fileLen(n, data);
    n.exact = len >= 0;
    if (n.exact) data.resize((size_t)len);
    n.size = (int64_t)data.size();
}

int BasicFs::rate()
{
    Node root;
    if (!loadFat()) return -1;
    bool plausible = !l_.fb || !fat_[0];
    Files f = list(root);
    int n = (int)root.child.size(), score = 0;
    for (int c = 0; c < l_.nclu; ++c) plausible = plausible && (fat(c) < l_.nclu || fat(c) >= 0xFD || isLast(fat(c)));
    if (f.missing == l_.dirn || f.bad > n || (!n && (!f.ended || !plausible))) return -1;
    if (!l_.fb) {
        int own = (l_.trk - l_.base) * l_.spt / l_.spc;
        score += own < l_.nclu && fat(own) == 0xFE ? 4 : -4;
    }
    if (plausible) score += 2;
    for (int i = 0; i < n; ++i) {
        Bytes d;
        Damage dm;
        chain((int)root.child[(size_t)i]->key, d, dm);
        if (dm.flags & (D_CHAIN | D_LOOP)) { score -= 2; continue; }
        ++score;
        if (!d.empty() && fileLen(*root.child[(size_t)i], d) >= 0) score += 4;
    }
    return score - f.bad * 2;
}

void BasicFs::attempt(BasicLayout l, int bonus, MountOpt const& opt, int& best, BasicLayout& hit)
{
    if (opt.spc) l.spc = opt.spc;
    if (opt.base >= 0) l.base = opt.base;
    if (l.trk >= g_.tracks()) return;
    l.nclu = (std::max(g_.tracks(), l.spt == 16 && l.heads == 2 ? 80 : 0) - l.base) * l.spt / l.spc;
    if (l.spt == 16 && l.spc == 8) l.nclu = std::min(l.nclu, l.fb ? 152 : 160);
    l.nclu = std::min(l.nclu, 0xC0);
    l_ = l;
    int s = rate();
    if (s < 0 || s + bonus <= best) return;
    best = s + bonus;
    hit = l;
}

bool BasicFs::mount(MountOpt const& opt, bool fb, int& score)
{
    g_ = disk_.geo_;
    if (!g_.valid() && disk_.size() <= 1100000) {
        bool fm = (disk_.size() - 26 * 128) % (26 * SEC) == 0;
        if (disk_.size() < 900000) g_ = Geo((int)((disk_.size() + 8191) / 8192), 2, 16, SEC);
        else g_ = Geo(77, 2, 26, SEC, fm ? 26 : 0, fm ? 128 : 0);
    }
    if (!g_.valid() || g_.bps != SEC || (g_.spt != 16 && g_.spt != 26)) return false;
    kanji_ = opt.kanji;
    whole_ = opt.whole;
    int best = -1;
    bool dd = g_.tracks() > 88;
    BasicLayout hit = s_layout[0];
    for (int i = 0; i < N_LAYOUT; ++i) {
        BasicLayout const& l = s_layout[i];
        if (l.fb != fb || l.spt != g_.spt || l.heads != g_.heads) continue;
        bool isDd = !strcmp(l.media, "2DD");
        if (isDd && !dd) continue;
        attempt(l, isDd == dd ? 3 : 0, opt, best, hit);
        for (BasicLayout k = l; isDd && fb && k.base > 0;) {
            k.base -= 2;
            attempt(k, 0, opt, best, hit);
        }
    }
    if (best < 0 && !fb && g_.heads == 2) {
        BasicLayout l = s_layout[g_.spt == 26 ? 6 : dd ? 5 : 4];
        for (l.trk = 2; l.trk < g_.tracks(); ++l.trk) {
            uint8_t a[SEC], b[SEC], c[SEC];
            if (sector(l.trk, l.fat1, a) == SEC_MISSING || sector(l.trk, l.fat1 + 1, b) == SEC_MISSING || sector(l.trk, l.fat1 + 2, c) == SEC_MISSING) continue;
            if (!memcmp(a, b, SEC) && !memcmp(a, c, SEC)) attempt(l, 0, opt, best, hit);
        }
    }
    if (best < 0) return false;
    l_ = hit;
    loadFat();
    score = 40 + std::min(best, 35);
    return true;
}

void BasicFs::info()
{
    int nfree = 0, res = 0;
    uint8_t id[SEC];
    for (int c = 0; c < l_.nclu; ++c) {
        nfree += fat(c) == 0xFF;
        res += fat(c) == 0xFE;
    }
    out("media      : %s\n", l_.media);
    out("directory  : C%d H%d R%d, %d sectors\n", l_.trk / l_.heads, l_.trk % l_.heads, l_.dir1, l_.dirn);
    out("FAT        : C%d H%d R%d, %d %s\n", l_.trk / l_.heads, l_.trk % l_.heads, l_.fat1, l_.nfat, l_.nfat > 1 ? "copies" : "copy");
    out("clusters   : %d of %d sectors from C%d H%d, %d free, %d reserved\n", l_.nclu, l_.spc, l_.base / l_.heads, l_.base % l_.heads, nfree, res);
    if ((l_.fb ? sector(0, 3, id) : sector(l_.trk, l_.fat1 - 1, id)) == SEC_MISSING) return;
    out("ID         :");
    for (int i = 0; i < 8; ++i) out(" %02X", id[i]);
    out("\n");
}

static FileSystem* mountBasic(Disk& d, MountOpt const& opt, int& score, bool fb)
{
    std::unique_ptr<BasicFs> f(new BasicFs(d));
    return f->mount(opt, fb, score) ? f.release() : 0;
}

FileSystem* mountFbasic(Disk& d, MountOpt const& opt, int& score) { return mountBasic(d, opt, score, true); }
FileSystem* mountN88(Disk& d, MountOpt const& opt, int& score)    { return mountBasic(d, opt, score, false); }

Media const g_fbasicMedia[] = {
    { "2d",  Geo(40, 2, 16, 256),          0, 0, "2D" },
    { "2dd", Geo(80, 2, 16, 256),          0, 1, "2DD" },
    { "2hd", Geo(77, 2, 26, 256, 26, 128), 0, 2, "2HD" },
    { 0, Geo(), 0, 0, 0 }
};

Media const g_n88Media[] = {
    { "2d",  Geo(40, 2, 16, 256),          0, 4, "2D" },
    { "2dd", Geo(80, 2, 16, 256),          0, 5, "2DD" },
    { "2hd", Geo(77, 2, 26, 256, 26, 128), 0, 6, "2HD" },
    { "1d",  Geo(40, 1, 16, 256),          0, 3, "1D" },
    { 0, Geo(), 0, 0, 0 }
};

static Kind detect(bool fb, Bytes const& d)
{
    long n = (long)d.size();
    if (!n) return KIND_ASCII;
    if (looksText(d)) return KIND_ASCII;
    long m = machineEnd(fb, &d[0], n);
    if (d[0] == 0xFF && n > 8) {
        long p = programEnd(fb, &d[0], n);
        if (p > 0 && p >= n - 2) return KIND_BASIC;
    }
    if (m > 0 && m <= n && m >= n - 2) return KIND_MACHINE;
    return KIND_DATA;
}

static std::string basicPart(std::string const& s, size_t max)
{
    std::string r = s.substr(0, sjisCut(s, max));
    for (size_t i = 0; i < r.size(); ++i)
        if ((unsigned char)r[i] < 0x20 || r[i] == 0x7F) r[i] = '_';
    return r;
}

static void makeBasic(Disk& disk, Media const& m, Node& root, MakeOpt const& opt)
{
    BasicLayout const& l = s_layout[m.param];
    Geo const& g = m.geo;
    auto pos = [&](int t, int r) { return g.trackPos(t) + (int64_t)(r - 1) * g.size(t); };
    uint8_t fat[SEC];
    int const fo = l.fb ? 5 : 0, esz = l.fb ? 32 : 16;
    memset(fat, 0xFF, SEC);
    if (l.fb) memset(fat, 0, 5);
    for (int i = fo + l.nclu; i < SEC; ++i) fat[i] = 0xFE;
    if (!l.fb) {
        for (int r = 0; r < l.spt; r += l.spc) fat[((l.trk - l.base) * l.spt + r) / l.spc] = 0xFE;
        if (g.spt0) fat[0] = 0xFE;
    }
    Bytes dir((size_t)(l.dirn * SEC), 0xFF);
    if (root.child.size() * (size_t)esz > dir.size()) fail("the directory is full (%d files)", l.dirn * SEC / esz);
    NameSet used(false);
    for (size_t i = 0; i < root.child.size(); ++i) {
        Node const& n = *root.child[i];
        uint8_t* e = &dir[i * (size_t)esz];
        std::string s = unescape(utf8ToSjis(n.name)), x, full;
        memset(e, 0, (size_t)esz);
        memset(e, ' ', l.fb ? 8 : 9);
        if (l.fb) {
            s = used.unique(basicPart(s, 8), "", 8);
            full = s;
        } else {
            size_t dot = s.rfind('.');
            if (dot && dot != std::string::npos) {
                x = basicPart(s.substr(dot + 1), 3);
                s = s.substr(0, dot);
            }
            s = used.unique(basicPart(s, 6), "." + x, 6);
            full = s + (x.empty() ? "" : "." + x);
            memcpy(e + 6, x.data(), x.size());
        }
        if (s.empty()) fail("no file name");
        memcpy(e, s.data(), s.size());
        if (full != unescape(utf8ToSjis(n.name))) renamed(opt, n, full);

        Kind kind = n.kind == KIND_NONE ? detect(l.fb, n.data) : n.kind;
        Bytes d = n.data;
        if (kind != KIND_DATA && kind != KIND_RANDOM && (d.size() % SEC || (kind == KIND_ASCII && (d.empty() || d[d.size() - 1] != 0x1A)))) d.push_back(0x1A);
        int secs = (int)((d.size() + SEC - 1) / SEC), clus = std::max(1, (secs + l.spc - 1) / l.spc), prev = -1, first = -1;
        d.resize((size_t)secs * SEC, 0);
        for (int k = 0, c = 0; k < clus; ++k) {
            while (c < l.nclu && fat[fo + c] != 0xFF) ++c;
            if (c == l.nclu) fail("the disk is full");
            int cnt = std::min(l.spc, secs - k * l.spc);
            fat[fo + c] = (uint8_t)(l.fb ? (cnt ? 0xC0 + cnt - 1 : 0xFD) : 0xC0 + cnt);
            if (prev >= 0) fat[fo + prev] = (uint8_t)c;
            else first = c;
            prev = c;
            for (int j = 0; j < cnt; ++j) {
                int q = c * l.spc + j;
                disk.write(pos(l.base + q / l.spt, q % l.spt + 1), &d[(size_t)(k * l.spc + j) * SEC], SEC);
            }
        }
        if (l.fb) {
            bool line = !n.data.empty() && n.data[0] >= '0' && n.data[0] <= '9';
            e[11] = (uint8_t)(kind == KIND_MACHINE ? 2 : kind == KIND_BASIC || (kind == KIND_ASCII && line) ? 0 : 1);
            e[12] = kind == KIND_ASCII ? 0xFF : 0;
            e[13] = kind == KIND_RANDOM ? 0xFF : 0;
            e[14] = (uint8_t)first;
        } else {
            e[9] = (uint8_t)((kind == KIND_MACHINE ? 0x01 : kind == KIND_BASIC ? 0x80 : 0) | (n.attr & AT_RO ? 0x10 : 0) |
                             (n.attr & AT_ENCODED ? 0x20 : 0) | (n.attr & AT_VERIFY ? 0x40 : 0));
            e[10] = (uint8_t)first;
        }
    }
    for (int i = 0; i < l.dirn; ++i) {
        int k = l.dir1 - 1 + i;
        disk.write(pos(l.trk + k / l.spt, k % l.spt + 1), &dir[(size_t)i * SEC], SEC);
    }
    for (int i = 0; i < l.nfat; ++i) disk.write(pos(l.trk, l.fat1 + i), fat, SEC);
    if (l.fb) disk.write(pos(0, 3), "S", 1);
}

void makeFbasic(Disk& d, Media const& m, Node& root, MakeOpt const& o) { makeBasic(d, m, root, o); }
void makeN88(Disk& d, Media const& m, Node& root, MakeOpt const& o)    { makeBasic(d, m, root, o); }
