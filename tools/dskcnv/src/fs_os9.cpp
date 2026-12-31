/* fs_os9.cpp - RBF of OS-9 / NitrOS-9 */
#include <string.h>
#include <algorithm>
#include "fs.h"

enum { LSN = 256, NAME_MAX_OS9 = 29, SEGS = 48, FD_SEG = 16 };

class Rbf : public FileSystem {
public:
    explicit Rbf(Disk& d) : FileSystem(d), base_(0), root_(0), kanji_(false) { memset(id_, 0, sizeof id_); }
    void info();
    void scan(Node& root) { scanDir(root, root_, 0); }
    void read(Node& n, Bytes& data) { n.damage = Damage(); readFd(n.key, data, n.damage, 0); }
    std::string label() const { return name(id_ + 31, 32); }
    bool mount(MountOpt const& opt, int& score);

private:
    int  lsn(uint32_t n, uint8_t* buf) const { return disk_.read(base_ + (int64_t)n * LSN, buf, LSN); }
    bool probe(int64_t at, bool& rootOk);
    bool readFd(uint32_t fd, Bytes& data, Damage& dm, uint8_t* head) const;
    std::string name(uint8_t const* p, size_t max) const;
    void scanDir(Node& dir, uint32_t fd, int depth);

    int64_t            base_;
    uint32_t           root_;
    bool               kanji_;
    uint8_t            id_[LSN];
    std::set<uint32_t> seen_;
};

bool Rbf::probe(int64_t at, bool& rootOk)
{
    uint8_t s[LSN], f[LSN];
    if (at < 0 || disk_.read(at, s, LSN) != SEC_OK) return false;
    uint32_t tot = be24(s), map = be16(s + 4), bit = be16(s + 6), dir = be24(s + 8);
    int64_t room = (disk_.size() - at) / LSN;
    if (!tot || !s[3] || !map || !isPow2(bit) || !dir || dir >= tot || dir >= room || tot > room + 64) return false;
    if ((map + 1) * 8 < tot / bit) return false;
    base_ = at;
    memcpy(id_, s, LSN);
    root_ = dir;
    rootOk = lsn(dir, f) == SEC_OK && (f[0] & 0x80) && be24(f + FD_SEG) && be24(f + FD_SEG) < tot;
    return true;
}

bool Rbf::mount(MountOpt const& opt, int& score)
{
    std::vector<int64_t> at;
    bool ok = false;
    if (opt.at() >= 0) {
        at.push_back(opt.at());
    } else {
        Geo const& g = disk_.geo_;
        at.push_back(0);
        if (g.valid() && g.tracks() > 2) at.push_back(g.trackPos(2));
        at.push_back(39 * LSN);
        at.push_back(32 * LSN);
        at.push_back(52 * LSN);
    }
    size_t i = 0, any = at.size();
    for (; i < at.size() && !ok; ++i)
        if (probe(at[i], ok) && any == at.size()) any = i;
    if (!ok) {
        if (any == at.size() || (!opt.forced() && opt.root < 0)) return false;
        probe(at[any], ok);
    }
    if (opt.root >= 0) root_ = (uint32_t)opt.root;
    kanji_ = opt.kanji;
    score = 85;
    return true;
}

std::string Rbf::name(uint8_t const* p, size_t max) const
{
    Bytes b;
    for (size_t i = 0; i < max && p[i]; ++i) {
        int c = p[i];
        if (!kanji_) {
            b.push_back((uint8_t)(c & 0x7F));
            if (c & 0x80) break;
        } else if (i + 1 == max || !p[i + 1]) {
            b.push_back((uint8_t)(c & 0x7F));
        } else {
            b.push_back((uint8_t)c);
            if (sjisLead(c)) b.push_back(p[++i]);
        }
    }
    return b.empty() ? "" : sjisToUtf8(&b[0], b.size());
}

bool Rbf::readFd(uint32_t fd, Bytes& data, Damage& dm, uint8_t* head) const
{
    uint8_t f[LSN];
    int st = lsn(fd, f);
    data.clear();
    if (head) memcpy(head, f, LSN);
    dm.sector(disk_, base_ + (int64_t)fd * LSN, st);
    if (st == SEC_MISSING) return false;
    uint32_t size = be32(f + 9);
    if ((int64_t)size > disk_.size()) {
        dm.chain((long)fd);
        return false;
    }
    data.resize(size);
    size_t o = 0;
    for (int k = 0; k < SEGS && o < size; ++k) {
        uint8_t const* g = f + FD_SEG + k * 5;
        uint32_t at = be24(g);
        unsigned n = be16(g + 3);
        if (!n) break;
        for (; n && o < size; --n, ++at, o += LSN) {
            size_t len = std::min<size_t>(LSN, size - o);
            int64_t p = base_ + (int64_t)at * LSN;
            disk_.read(p, &data[o], len);
            dm.sector(disk_, p, disk_.flag(p, LSN));
        }
    }
    if (o < size) dm.chain((long)fd);
    return true;
}

void Rbf::scanDir(Node& dir, uint32_t fd, int depth)
{
    Bytes d;
    Damage dm;
    if (depth > 32 || !seen_.insert(fd).second) {
        dir.damage.flags |= D_LOOP | D_DIR;
        return;
    }
    readFd(fd, d, dm, 0);
    if (dm.flags) dm.flags |= D_DIR;
    dir.damage = dm;
    for (size_t o = 0; o + 32 <= d.size(); o += 32) {
        uint8_t const* e = &d[o];
        uint8_t f[LSN];
        if ((e[0] & (kanji_ ? 0xFF : 0x7F)) <= ' ') continue;
        std::string nm = name(e, NAME_MAX_OS9);
        if (nm == "." || nm == "..") continue;
        uint32_t at = be24(e + NAME_MAX_OS9);
        int st = lsn(at, f);
        Node* n = dir.add(nm, (f[0] & 0x80) != 0);
        n->key = at;
        n->attr = (f[0] & 0x24 ? AT_EXEC : 0) | (f[0] & 0x02 ? 0 : AT_RO);
        n->time.year = 1900 + f[3];
        n->time.mon = f[4];
        n->time.day = f[5];
        n->time.hour = f[6];
        n->time.min = f[7];
        n->size = n->dir ? 0 : (int64_t)be32(f + 9);
        for (int k = 0; k < 8; ++k) n->note += f[0] & 0x80 >> k ? "dsewrewr"[k] : '-';
        if (st == SEC_MISSING) n->damage.sector(disk_, base_ + (int64_t)at * LSN, st);
        else if (n->dir) scanDir(*n, at, depth + 1);
    }
}

void Rbf::info()
{
    if (base_) out("volume at  : byte %lld (sector %lld)\n", (long long)base_, (long long)base_ / LSN);
    out("volume     : %s\n", label().c_str());
    out("sectors    : %u, %u per cluster, %u per track, format %02X\n", be24(id_), be16(id_ + 6), be16(id_ + 17), id_[16]);
    out("areas      : bitmap %u bytes, root directory at the LSN %u\n", be16(id_ + 4), root_);
    if (be16(id_ + 24)) out("boot file  : LSN %u, %u bytes\n", be24(id_ + 21), be16(id_ + 24));
}

FileSystem* mountOs9(Disk& d, MountOpt const& opt, int& score)
{
    std::unique_ptr<Rbf> f(new Rbf(d));
    return f->mount(opt, score) ? f.release() : 0;
}

enum { DS = 1, MFM = 2, TPI96 = 4 };

Media const g_os9Media[] = {
    { "2d",     Geo(40, 2, 16, 256),          0,          DS | MFM,         "FM-7, FM-11, MB-S1 2D" },
    { "2dd",    Geo(80, 2, 16, 256),          0,          DS | MFM | TPI96, "FM77AV40 2DD" },
    { "2hd",    Geo(77, 2, 26, 256, 26, 128), 39 * LSN,   DS | MFM,         "FM-11 2HD" },
    { "mb2hd",  Geo(77, 2, 26, 256),          52 * LSN,   DS | MFM,         "MB-S1 2HD" },
    { "coco35", Geo(35, 1, 18, 256),          0,          MFM,              "CoCo 160K" },
    { "coco40", Geo(40, 2, 18, 256),          0,          DS | MFM,         "CoCo 360K" },
    { "coco80", Geo(80, 2, 18, 256),          0,          DS | MFM | TPI96, "CoCo 720K" },
    { 0, Geo(), 0, 0, 0 }
};

class RbfMaker {
public:
    RbfMaker(Disk& d, MakeOpt const& opt) : disk_(d), opt_(opt), base_(0), tot_(0), clu_(1), next_(0) {}
    void run(Media const& m, Node& root);

private:
    void     put(uint32_t n, uint8_t const* p, size_t len) { disk_.write(base_ + (int64_t)n * LSN, p, len); }
    uint32_t alloc(size_t bytes, uint32_t& secs);
    void     writeFd(uint32_t fd, Node const& n, uint32_t size, uint32_t secs, int links);
    std::string fit(Node const& n, NameSet& used) const;
    uint32_t file(Node& n, uint32_t parent);

    Disk&          disk_;
    MakeOpt const& opt_;
    int64_t        base_;
    uint32_t       tot_, clu_, next_;
};

uint32_t RbfMaker::alloc(size_t bytes, uint32_t& secs)
{
    uint32_t n = 1 + (uint32_t)((bytes + LSN - 1) / LSN), at = next_;
    n = (n + clu_ - 1) / clu_ * clu_;
    if (at + n > tot_) fail("the disk is full");
    next_ += n;
    secs = n - 1;
    return at;
}

std::string RbfMaker::fit(Node const& n, NameSet& used) const
{
    std::string s = utf8ToSjis(n.name), r;
    for (size_t i = 0; i < s.size(); ++i) {
        int c = (unsigned char)s[i];
        if (opt_.kanji && sjisLead(c) && i + 1 < s.size()) {
            r += s[i];
            r += s[++i];
        } else if ((c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || c == '_' || c == '.' || c == '-' || c == '$') {
            r += (char)c;
        } else {
            if (sjisLead(c)) ++i;
            r += '_';
        }
    }
    if (r.empty()) r = "_";
    r = used.unique(r.substr(0, sjisCut(r, NAME_MAX_OS9 - 1)), "", NAME_MAX_OS9 - 1);
    if (r != s || s != utf8ToSjis(n.name)) renamed(opt_, n, r);
    return r;
}

static void nameEnd(uint8_t* p, std::string const& s)
{
    memcpy(p, s.data(), s.size());
    if (!s.empty()) p[s.size() - 1] |= 0x80;
}

static bool isModule(Bytes const& b)
{
    if (b.size() < 9 || b[0] != 0x87 || b[1] != 0xCD) return false;
    uint8_t x = 0;
    for (int i = 0; i < 9; ++i) x ^= b[(size_t)i];
    return x == 0xFF;
}

void RbfMaker::writeFd(uint32_t fd, Node const& n, uint32_t size, uint32_t secs, int links)
{
    uint8_t f[LSN] = { 0 };
    bool exec = n.dir || (n.attr & AT_EXEC) || isModule(n.data);
    Stamp t = n.time.valid() && n.time.year < 2156 ? n.time : Stamp::now();
    f[0] = (uint8_t)((n.dir ? 0x80 : 0) | 0x09 | (n.attr & AT_RO ? 0 : 0x02) | (exec ? 0x24 : 0));
    f[3] = (uint8_t)(t.year - 1900);
    f[4] = (uint8_t)t.mon;
    f[5] = (uint8_t)t.day;
    f[6] = (uint8_t)t.hour;
    f[7] = (uint8_t)t.min;
    f[8] = (uint8_t)links;
    putBe32(f + 9, size);
    f[13] = f[3];
    f[14] = f[4];
    f[15] = f[5];
    uint32_t at = fd + 1;
    for (int k = 0; secs; ++k) {
        uint32_t c = std::min(secs, 0xFFFFu);
        if (k == SEGS) fail("the file is too large: %s", n.name.c_str());
        putBe24(f + FD_SEG + k * 5, at);
        putBe16(f + FD_SEG + k * 5 + 3, c);
        at += c;
        secs -= c;
    }
    put(fd, f, LSN);
}

uint32_t RbfMaker::file(Node& n, uint32_t parent)
{
    uint32_t secs;
    if (!n.dir) {
        uint32_t fd = alloc(n.data.size(), secs);
        writeFd(fd, n, (uint32_t)n.data.size(), secs, 1);
        if (!n.data.empty()) put(fd + 1, &n.data[0], n.data.size());
        return fd;
    }
    Bytes d((n.child.size() + 2) * 32);
    uint32_t fd = alloc(std::max<size_t>(d.size(), 7 * LSN), secs);
    NameSet used(true);
    nameEnd(&d[0], "..");
    putBe24(&d[NAME_MAX_OS9], parent ? parent : fd);
    nameEnd(&d[32], ".");
    putBe24(&d[32 + NAME_MAX_OS9], fd);
    for (size_t i = 0; i < n.child.size(); ++i) {
        uint8_t* e = &d[(i + 2) * 32];
        nameEnd(e, fit(*n.child[i], used));
        putBe24(e + NAME_MAX_OS9, file(*n.child[i], fd));
    }
    writeFd(fd, n, (uint32_t)d.size(), secs, 1);
    put(fd + 1, &d[0], d.size());
    return fd;
}

void RbfMaker::run(Media const& m, Node& root)
{
    Geo const& g = m.geo;
    uint8_t s[LSN] = { 0 };
    base_ = m.offset;
    tot_ = (uint32_t)((disk_.size() - base_) / LSN);
    if (tot_ > 0xFFFFFF) fail("the disk is too large for RBF");
    while (tot_ / clu_ > 0x7FFF8) clu_ *= 2;
    uint32_t bits = (tot_ + clu_ - 1) / clu_, map = (bits + 7) / 8;
    next_ = 1 + (map + LSN - 1) / LSN;
    next_ = (next_ + clu_ - 1) / clu_ * clu_;
    uint32_t dir = file(root, 0);

    Bytes bm((map + LSN - 1) / LSN * LSN, 0xFF);
    for (uint32_t c = (next_ + clu_ - 1) / clu_; c < tot_ / clu_; ++c) bm[c / 8] &= (uint8_t)~(0x80 >> (c & 7));
    put(1, &bm[0], bm.size());

    int spt = g.valid() ? g.spt * g.bps / LSN : 32, cyls = g.valid() ? g.cyls - (int)(m.offset ? 1 : 0) : (int)std::min(tot_ / 64, 0xFFFFu);
    Stamp t = Stamp::now();
    putBe24(s, tot_);
    s[3] = (uint8_t)spt;
    putBe16(s + 4, map);
    putBe16(s + 6, clu_);
    putBe24(s + 8, dir);
    s[13] = 0xFF;
    putBe16(s + 14, (unsigned)(t.unixTime() & 0xFFFF));
    s[16] = (uint8_t)m.param;
    putBe16(s + 17, (unsigned)spt);
    s[26] = (uint8_t)(t.year - 1900);
    s[27] = (uint8_t)t.mon;
    s[28] = (uint8_t)t.day;
    s[29] = (uint8_t)t.hour;
    s[30] = (uint8_t)t.min;
    std::string l = utf8ToSjis(opt_.label.empty() ? "Disk" : opt_.label);
    nameEnd(s + 31, l.substr(0, sjisCut(l, 31)));
    s[63] = 1;
    s[66] = (uint8_t)(g.valid() ? 0x20 : 0x80);
    s[67] = (uint8_t)(m.param & MFM ? 1 | (m.param & TPI96 ? 2 : 0) : 0);
    putBe16(s + 68, (unsigned)cyls);
    s[70] = (uint8_t)(g.valid() ? g.heads : 2);
    s[71] = 1;
    putBe16(s + 72, (unsigned)spt);
    putBe16(s + 74, (unsigned)spt);
    s[76] = 3;
    s[77] = 8;
    put(0, s, LSN);
}

bool customOs9(Geo const& g, Media& m)
{
    if ((g.spt * g.bps) % LSN || g.spt * g.bps / LSN > 255) return false;
    m.geo = g;
    m.offset = g.spt0 ? g.trackPos(1) : 0;
    m.param = (g.heads > 1 ? DS : 0) | MFM | (g.cyls > 45 ? TPI96 : 0);
    return true;
}

void makeOs9(Disk& d, Media const& m, Node& root, MakeOpt const& o)
{
    root.dir = true;
    RbfMaker(d, o).run(m, root);
}
