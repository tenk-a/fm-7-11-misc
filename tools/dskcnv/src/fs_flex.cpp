/* fs_flex.cpp - FLEX and UniFLEX */
#include <string.h>
#include <algorithm>
#include "fs.h"

enum { SEC = 256, BODY = 252, ENT = 24 };

static int year4(int y) { return y < 75 ? 2000 + y : 1900 + y; }

class Flex : public FileSystem {
public:
    explicit Flex(Disk& d) : FileSystem(d), base_(0), tracks_(0), secs_(0), secs0_(0), doubt_(false), whole_(false) { memset(sir_, 0, sizeof sir_); }
    void info();
    void scan(Node& root);
    void read(Node& n, Bytes& data);
    std::string label() const { return text(sir_ + 16, 11); }
    bool mount(MountOpt const& opt, int& score);

private:
    int64_t pos(int t, int s) const;
    bool    probe(int64_t at);
    bool    directory(int& starts, int& files) const;
    static std::string text(uint8_t const* p, size_t n);

    int64_t base_;
    int     tracks_, secs_, secs0_;
    bool    doubt_, whole_;
    uint8_t sir_[SEC];
};

std::string Flex::text(uint8_t const* p, size_t n)
{
    size_t k = 0;
    while (k < n && p[k]) ++k;
    while (k && p[k - 1] == ' ') --k;
    return sjisToUtf8(p, k);
}

int64_t Flex::pos(int t, int s) const
{
    if (s < 1 || s > (t ? secs_ : secs0_) || t >= tracks_) return -1;
    return base_ + (t ? secs0_ + (int64_t)(t - 1) * secs_ + s - 1 : s - 1) * SEC;
}

bool Flex::directory(int& starts, int& files) const
{
    int t = 0, s = 5;
    uint8_t b[SEC], f[SEC];
    starts = files = 0;
    for (int guard = 0; (t || s) && guard < 64; ++guard) {
        int64_t p = pos(t, s);
        if (p < 0 || disk_.read(p, b, SEC) == SEC_MISSING) return guard > 0;
        for (int o = 16; o + ENT <= SEC; o += ENT) {
            uint8_t const* e = b + o;
            if (!e[0]) return true;
            if (e[0] & 0x80) continue;
            for (int i = 0; i < 11; ++i)
                if (e[i] && (e[i] < 0x20 || e[i] > 0x7E)) return guard > 0;
            p = pos(e[13], e[14]);
            if (p < 0 && be16(e + 17)) return guard > 0;
            ++files;
            starts += p >= 0 && disk_.read(p, f, SEC) != SEC_MISSING && be16(f + 2) == (e[19] ? 0u : 1u);
        }
        t = b[0];
        s = b[1];
    }
    return true;
}

bool Flex::probe(int64_t at)
{
    static int const track0[] = { 10, 15, 20, 30 };
    int64_t room = (disk_.size() - at) / SEC;
    int best = -1, hit = 0, starts, files, most = 0;
    if (disk_.read(at + 2 * SEC, sir_, SEC) == SEC_MISSING) return false;
    base_ = at;
    tracks_ = sir_[0x26] + 1;
    secs_ = sir_[0x27];
    int64_t need = (int64_t)tracks_ * secs_;
    if (secs_ < 5 || tracks_ < 2 || sir_[0x1D] >= tracks_ || sir_[0x1E] > secs_ || need * 2 < room) return false;
    doubt_ = need > room + 256 || be16(sir_ + 0x21) > need || sir_[0x23] > 12 || sir_[0x24] > 31;
    int last = (int)std::max<int64_t>(0, room - (int64_t)(tracks_ - 1) * secs_);
    for (int i = -2; i < 4; ++i) {
        secs0_ = i == -2 ? secs_ : i == -1 ? last : track0[i];
        if (secs0_ < 5 || secs0_ > secs_ || !directory(starts, files) || starts <= best) continue;
        best = starts;
        hit = secs0_;
        most = files;
    }
    secs0_ = hit;
    return best >= 0 && (!doubt_ || (most && best * 2 > most));
}

bool Flex::mount(MountOpt const& opt, int& score)
{
    Geo const& g = disk_.geo_;
    whole_ = opt.whole;
    score = 80;
    bool ok = opt.at() >= 0 ? probe(opt.at()) : probe(0) || (g.valid() && g.tracks() > 1 && probe(g.trackPos(1)));
    if (doubt_) score = 50;
    return ok;
}

void Flex::scan(Node& root)
{
    int t = 0, s = 5;
    for (int guard = 0; t || s; ++guard) {
        uint8_t b[SEC];
        int64_t p = pos(t, s);
        if (p < 0 || guard > tracks_ * secs_) {
            root.damage.chain(t * 256 + s);
            root.damage.flags |= D_DIR;
            break;
        }
        int st = disk_.read(p, b, SEC);
        root.damage.sector(disk_, p, st);
        if (st != SEC_OK) root.damage.flags |= D_DIR;
        for (int o = 16; o + ENT <= SEC; o += ENT) {
            uint8_t const* e = b + o;
            if (!e[0]) return;
            if (e[0] & 0x80) continue;
            std::string x = text(e + 8, 3);
            Node* n = root.add(text(e, 8) + (x.empty() ? "" : "." + x), false);
            n->key = (uint32_t)e[13] << 8 | e[14];
            n->key2 = be16(e + 17);
            n->attr = e[11] & 0x80 ? AT_RO : 0;
            if (e[19]) n->kind = KIND_RANDOM;
            if (e[19]) n->note = "random";
            n->time.mon = e[21];
            n->time.day = e[22];
            n->time.year = year4(e[23]);
            n->size = (int64_t)n->key2 * BODY;
        }
        t = b[0];
        s = b[1];
    }
}

void Flex::read(Node& n, Bytes& data)
{
    int t = (int)(n.key >> 8), s = (int)(n.key & 255);
    data.clear();
    n.damage = Damage();
    for (uint32_t k = 0; k < n.key2; ++k) {
        uint8_t b[SEC];
        int64_t p = pos(t, s);
        if (p < 0 || (!t && !s)) {
            n.damage.chain(t * 256 + s);
            break;
        }
        n.damage.sector(disk_, p, disk_.read(p, b, SEC));
        if (n.kind != KIND_RANDOM || k >= 2) data.insert(data.end(), b + 4, b + SEC);
        t = b[0];
        s = b[1];
    }
    n.exact = false;
    if (!whole_ && !data.empty()) {
        size_t e = data.size(), low = e - BODY;
        while (e > low && !data[e - 1]) --e;
        Bytes cut(data.begin(), data.begin() + (long)e);
        if (looksText(cut)) {
            data.swap(cut);
            n.exact = true;
        }
    }
    n.size = (int64_t)data.size();
}

void Flex::info()
{
    if (base_) out("volume at  : byte %lld\n", (long long)base_);
    out("volume     : %s #%u, %02d-%02d-%02d\n", label().c_str(), be16(sir_ + 0x1B), sir_[0x25], sir_[0x23], sir_[0x24]);
    out("sectors    : %d tracks x %d%s, %u free\n", tracks_, secs_, secs0_ < secs_ ? strfmt(" (track 0: %d)", secs0_).c_str() : "", be16(sir_ + 0x21));
}

FileSystem* mountFlex(Disk& d, MountOpt const& opt, int& score)
{
    std::unique_ptr<Flex> f(new Flex(d));
    return f->mount(opt, score) ? f.release() : 0;
}

Media const g_flexMedia[] = {
    { "2d",    Geo(40, 2, 16, 256),          0,        32, "FM-7, FM-11, MB-S1 2D" },
    { "2dd",   Geo(80, 2, 16, 256),          0,        32, "FM77AV40 2DD" },
    { "2hd",   Geo(77, 2, 26, 256, 26, 128), 26 * 128, 26, "FM-11 2HD" },
    { "mb2hd", Geo(77, 2, 26, 256),          0,        26, "MB-S1 2HD" },
    { "ss35",  Geo(35, 1, 10, 256),          0,        10, "35 x 10" },
    { "ss40",  Geo(40, 1, 10, 256),          0,        10, "40 x 10" },
    { "ds40",  Geo(40, 2, 18, 256),          0,        36, "40 x 36" },
    { "ds80",  Geo(80, 2, 18, 256),          0,        36, "80 x 36" },
    { 0, Geo(), 0, 0, 0 }
};

static std::string flexName(std::string const& s, size_t max)
{
    std::string r;
    for (size_t i = 0; i < s.size() && r.size() < max; ++i) {
        int c = (unsigned char)s[i];
        bool ok = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || c == '-' || c == '_';
        if (sjisLead(c)) ++i;
        r += ok ? (char)c : '_';
    }
    return r;
}

bool customFlex(Geo const& g, Media& m)
{
    int secs = g.spt * (g.hd() ? 1 : g.heads) * g.bps / SEC;
    if ((g.spt * g.bps) % SEC || secs > 255) return false;
    m.geo = g;
    m.offset = g.spt0 ? g.trackPos(1) : 0;
    m.param = secs;
    return true;
}

void makeFlex(Disk& disk, Media const& m, Node& root, MakeOpt const& opt)
{
    int64_t total = (disk.size() - m.offset) / SEC;
    int secs = m.geo.valid() ? m.param : 252, tracks = (int)(total / secs);
    if (tracks > 256) fail("the disk is too large for FLEX");
    if (tracks < 2) fail("the disk is too small");
    int const last = tracks * secs;
    auto pos = [&](int n) { return m.offset + (int64_t)n * SEC; };
    auto link = [&](uint8_t* b, int n) {
        b[0] = (uint8_t)(n < last ? n / secs : 0);
        b[1] = (uint8_t)(n < last ? n % secs + 1 : 0);
    };
    int next = secs;
    auto take = [&]() {
        if (next >= last) fail("the disk is full");
        return next++;
    };
    NameSet used(true);
    std::vector<int> dirs;
    std::vector<Bytes> dirData;
    for (int s = 4; s < secs; ++s) dirs.push_back(s);
    size_t slot = 0;
    for (size_t i = 0; i < root.child.size(); ++i, ++slot) {
        Node& n = *root.child[i];
        std::string up = upperAscii(utf8ToSjis(n.name));
        size_t dot = up.rfind('.');
        std::string ext = dot == std::string::npos ? "" : flexName(up.substr(dot + 1), 3), stem = flexName(up.substr(0, dot), 8);
        if (stem.empty() || !(stem[0] >= 'A' && stem[0] <= 'Z')) stem = "F" + stem.substr(0, 7);
        stem = used.unique(stem, ext.empty() ? "" : "." + ext, 8);
        std::string full = stem + (ext.empty() ? "" : "." + ext);
        if (full != up) renamed(opt, n, full);
        size_t cnt = std::max<size_t>(1, (n.data.size() + BODY - 1) / BODY);
        if (cnt > 0xFFFF || next + (int64_t)cnt > last) fail("the disk is full");
        int first = next;
        for (size_t k = 0; k < cnt; ++k) {
            uint8_t b[SEC] = { 0 };
            int at = take();
            if (k + 1 < cnt) link(b, at + 1);
            putBe16(b + 2, (unsigned)(k + 1));
            size_t o = k * BODY;
            if (o < n.data.size()) memcpy(b + 4, &n.data[o], std::min<size_t>(BODY, n.data.size() - o));
            disk.write(pos(at), b, SEC);
        }
        if (slot / 10 >= dirs.size()) dirs.push_back(take());
        while (dirData.size() <= slot / 10) dirData.push_back(Bytes(SEC, 0));
        uint8_t* e = &dirData[slot / 10][16 + slot % 10 * ENT];
        uint8_t b[2];
        Stamp t = n.time.valid() ? n.time : Stamp::now();
        memcpy(e, stem.data(), stem.size());
        memcpy(e + 8, ext.data(), ext.size());
        e[11] = (uint8_t)(n.attr & AT_RO ? 0x80 : 0);
        link(b, first);
        memcpy(e + 13, b, 2);
        link(b, first + (int)cnt - 1);
        memcpy(e + 15, b, 2);
        putBe16(e + 17, (unsigned)cnt);
        e[21] = (uint8_t)t.mon;
        e[22] = (uint8_t)t.day;
        e[23] = (uint8_t)(t.year % 100);
    }
    for (size_t k = 0; k < dirs.size(); ++k) {
        Bytes b = k < dirData.size() ? dirData[k] : Bytes(SEC, 0);
        if (k + 1 < dirs.size()) link(&b[0], dirs[k + 1]);
        disk.write(pos(dirs[k]), &b[0], SEC);
    }
    for (int n = next; n < last; ++n) {
        uint8_t b[SEC] = { 0 };
        link(b, n + 1);
        disk.write(pos(n), b, SEC);
    }
    uint8_t s[SEC] = { 0 };
    std::string l = upperAscii(utf8ToSjis(opt.label.empty() ? "DISK" : opt.label));
    Stamp t = Stamp::now();
    memcpy(s + 16, l.data(), sjisCut(l, 11));
    s[0x1C] = 1;
    if (next < last) {
        link(s + 0x1D, next);
        link(s + 0x1F, last - 1);
    }
    putBe16(s + 0x21, (unsigned)(last - next));
    s[0x23] = (uint8_t)t.mon;
    s[0x24] = (uint8_t)t.day;
    s[0x25] = (uint8_t)(t.year % 100);
    s[0x26] = (uint8_t)(tracks - 1);
    s[0x27] = (uint8_t)secs;
    disk.write(pos(2), s, SEC);
}

enum { BLK = 512, FDN = 64, FM_BUSY = 1, FM_BLOCK = 2, FM_CHAR = 4, FM_DIR = 8, LIST = 100, FREE_FDN = 50, UF_NAME = 14 };
static int64_t const EPOCH1980 = 315532800;

class Uniflex : public FileSystem {
public:
    explicit Uniflex(Disk& d) : FileSystem(d), base_(0), swapped_(false) { memset(sir_, 0, sizeof sir_); }
    void info();
    void scan(Node& root) { scanDir(root, 1, 0); }
    void read(Node& n, Bytes& data) { n.damage = Damage(); readFdn(n.key, data, n.damage); }
    std::string label() const { return text(sir_ + 26, UF_NAME); }
    bool mount(MountOpt const& opt, int& score);

private:
    int  block(uint32_t n, uint8_t* b) const;
    bool probe(int64_t at, bool swapped);
    int  fdn(uint32_t n, uint8_t* f) const;
    void blocks(uint32_t blk, int level, size_t need, std::vector<uint32_t>& v, Damage& dm) const;
    void readFdn(uint32_t n, Bytes& data, Damage& dm) const;
    void scanDir(Node& dir, uint32_t n, int depth);
    static std::string text(uint8_t const* p, size_t n) { return sjisToUtf8(p, strnlen((char const*)p, n)); }

    int64_t            base_;
    bool               swapped_;
    uint8_t            sir_[BLK];
    std::set<uint32_t> seen_;
};

int Uniflex::block(uint32_t n, uint8_t* b) const
{
    int f = disk_.read(base_ + (int64_t)n * BLK, b, BLK);
    if (swapped_)
        for (int i = 0; i < BLK; i += 2) std::swap(b[i], b[i + 1]);
    return f;
}

int Uniflex::fdn(uint32_t n, uint8_t* f) const
{
    uint8_t b[BLK];
    int st = block(2 + (n - 1) / 8, b);
    memcpy(f, b + (n - 1) % 8 * FDN, FDN);
    return st;
}

bool Uniflex::probe(int64_t at, bool swapped)
{
    uint8_t f[FDN];
    base_ = at;
    swapped_ = swapped;
    if (at < 0 || block(1, sir_) == SEC_MISSING) return false;
    uint32_t nf = be16(sir_ + 16), nb = be24(sir_ + 18);
    if (!nf || nf >= nb || nb > (disk_.size() - at) / BLK + 1 || sir_[88] > FREE_FDN || sir_[189] > LIST) return false;
    fdn(1, f);
    return (f[0] & (FM_BUSY | FM_DIR)) == (FM_BUSY | FM_DIR) && be32(f + 5) >= 32 && be24(f + 9) >= 2 + nf && be24(f + 9) <= nb;
}

bool Uniflex::mount(MountOpt const& opt, int& score)
{
    Geo const& g = disk_.geo_;
    std::vector<int64_t> at;
    score = 85;
    if (opt.at() >= 0) {
        at.push_back(opt.at());
    } else {
        at.push_back(0);
        if (g.valid() && g.tracks() > 1) at.push_back(g.trackPos(1));
    }
    for (size_t i = 0; i < at.size() * 2; ++i)
        if (probe(at[i / 2], i & 1)) return true;
    return false;
}

void Uniflex::blocks(uint32_t blk, int level, size_t need, std::vector<uint32_t>& v, Damage& dm) const
{
    uint8_t b[BLK];
    if (!blk) {
        size_t n = 128;
        while (level--) n *= 128;
        v.resize(std::min(need, v.size() + n), 0);
        return;
    }
    dm.sector(disk_, base_ + (int64_t)blk * BLK, block(blk, b));
    for (int i = 0; i < 128 && v.size() < need; ++i) {
        uint32_t a = be24(b + 3 * i);
        if (level) blocks(a, level - 1, need, v, dm);
        else v.push_back(a);
    }
}

void Uniflex::readFdn(uint32_t n, Bytes& data, Damage& dm) const
{
    uint8_t f[FDN], b[BLK];
    int st = fdn(n, f);
    data.clear();
    dm.sector(disk_, base_ + (int64_t)(2 + (n - 1) / 8) * BLK, st);
    uint32_t size = be32(f + 5);
    if (st == SEC_MISSING || (int64_t)size > disk_.size()) {
        dm.chain((long)n);
        return;
    }
    std::vector<uint32_t> v;
    size_t need = (size + BLK - 1) / BLK;
    for (int i = 0; i < 10 && v.size() < need; ++i) v.push_back(be24(f + 9 + 3 * i));
    for (int l = 0; l < 3 && v.size() < need; ++l) blocks(be24(f + 39 + 3 * l), l, need, v, dm);
    data.resize(v.size() * BLK);
    for (size_t i = 0; i < v.size(); ++i) {
        if (!v[i]) continue;
        dm.sector(disk_, base_ + (int64_t)v[i] * BLK, block(v[i], b));
        memcpy(&data[i * BLK], b, BLK);
    }
    data.resize(size);
}

void Uniflex::scanDir(Node& dir, uint32_t num, int depth)
{
    Bytes d;
    Damage dm;
    if (depth > 32 || !seen_.insert(num).second) {
        dir.damage.flags |= D_LOOP | D_DIR;
        return;
    }
    readFdn(num, d, dm);
    if (dm.flags) dm.flags |= D_DIR;
    dir.damage = dm;
    for (size_t o = 0; o + 16 <= d.size(); o += 16) {
        uint8_t f[FDN];
        uint32_t k = be16(&d[o]);
        std::string nm = text(&d[o + 2], UF_NAME);
        if (!k || nm.empty() || nm == "." || nm == "..") continue;
        int st = fdn(k, f);
        Node* n = dir.add(nm, (f[0] & FM_DIR) != 0);
        n->key = k;
        n->special = (f[0] & (FM_BLOCK | FM_CHAR)) != 0;
        n->attr = (f[1] & 0x24 ? AT_EXEC : 0) | (f[1] & 0x02 ? 0 : AT_RO);
        n->time = Stamp::fromUnix((int64_t)be32(f + 48) + EPOCH1980);
        n->size = n->dir || n->special ? 0 : (int64_t)be32(f + 5);
        for (int i = 0; i < 6; ++i) n->note += f[1] & 1 << i ? "rwxrwx"[i] : '-';
        if (n->special) n->note += strfmt(" %s %d,%d", f[0] & FM_BLOCK ? "block" : "char", f[9], f[10]);
        if (st == SEC_MISSING) n->damage.sector(disk_, base_ + (int64_t)(2 + (k - 1) / 8) * BLK, st);
        else if (n->dir) scanDir(*n, k, depth + 1);
    }
}

void Uniflex::info()
{
    if (base_) out("volume at  : byte %lld\n", (long long)base_);
    out("volume     : %s, pack %s\n", label().c_str(), text(sir_ + 40, UF_NAME).c_str());
    out("blocks     : %u, %u free, swap %u from the block %u\n", be24(sir_ + 18) + 1, be24(sir_ + 21), be16(sir_ + 63), be24(sir_ + 60));
    out("fdns       : %u, %u free\n", be16(sir_ + 16) * 8, be16(sir_ + 24));
    if (swapped_) out("byte order : swapped in 16-bit words\n");
}

FileSystem* mountUniflex(Disk& d, MountOpt const& opt, int& score)
{
    std::unique_ptr<Uniflex> f(new Uniflex(d));
    return f->mount(opt, score) ? f.release() : 0;
}

Media const g_uniflexMedia[] = {
    { "2d",    Geo(40, 2, 16, 256),          0,        0, "FM77AV, FM-11, MB-S1 2D" },
    { "2dd",   Geo(80, 2, 16, 256),          0,        0, "FM77AV40 2DD" },
    { "2hd",   Geo(77, 2, 26, 256),          26 * 256, 0, "FM-11 2HD" },
    { "mb2hd", Geo(77, 2, 26, 256),          26 * 256, 0, "MB-S1 2HD" },
    { 0, Geo(), 0, 0, 0 }
};

class UniflexMaker {
public:
    UniflexMaker(Disk& d, MakeOpt const& opt) : disk_(d), opt_(opt), base_(0), last_(0), next_(0), used_(0) {}
    void run(Media const& m, Node& root);

private:
    void     put(uint32_t n, void const* p, size_t len) { disk_.write(base_ + (int64_t)n * BLK, p, len); }
    uint32_t alloc();
    uint32_t indirect(std::vector<uint32_t> const& v, size_t& at, int level);
    void     file(Node& n, uint32_t num, uint32_t parent);
    void     store(Node const& n, uint32_t num, Bytes const& data, int links);

    Disk&          disk_;
    MakeOpt const& opt_;
    int64_t        base_;
    uint32_t       last_, next_, used_;
    Bytes          fdns_;
};

uint32_t UniflexMaker::alloc()
{
    if (next_ > last_) fail("the disk is full");
    return next_++;
}

uint32_t UniflexMaker::indirect(std::vector<uint32_t> const& v, size_t& at, int level)
{
    uint8_t b[BLK] = { 0 };
    if (at >= v.size()) return 0;
    uint32_t n = alloc();
    for (int i = 0; i < 128 && at < v.size(); ++i) putBe24(b + 3 * i, level ? indirect(v, at, level - 1) : v[at++]);
    put(n, b, BLK);
    return n;
}

void UniflexMaker::store(Node const& n, uint32_t num, Bytes const& data, int links)
{
    uint8_t* f = &fdns_[(num - 1) * FDN];
    std::vector<uint32_t> v;
    for (size_t o = 0; o < data.size(); o += BLK) {
        v.push_back(alloc());
        put(v.back(), &data[o], std::min<size_t>(BLK, data.size() - o));
    }
    bool exec = n.dir || (n.attr & AT_EXEC);
    f[0] = (uint8_t)(FM_BUSY | (n.dir ? FM_DIR : 0));
    f[1] = (uint8_t)(0x09 | (n.attr & AT_RO ? 0 : 0x02) | (exec ? 0x24 : 0));
    f[2] = (uint8_t)std::min(links, 255);
    putBe32(f + 5, (uint32_t)data.size());
    size_t at = 0;
    for (int i = 0; i < 10 && at < v.size(); ++i) putBe24(f + 9 + 3 * i, v[at++]);
    for (int l = 0; l < 3; ++l) putBe24(f + 39 + 3 * l, indirect(v, at, l));
    int64_t t = (n.time.valid() ? n.time : Stamp::now()).unixTime() - EPOCH1980;
    putBe32(f + 48, (uint32_t)std::max<int64_t>(0, t));
}

static std::string uniflexName(Node const& n, NameSet& used, MakeOpt const& opt)
{
    std::string s = utf8ToSjis(n.name), r;
    for (size_t i = 0; i < s.size(); ++i) r += s[i] == '/' || (unsigned char)s[i] < 0x20 ? '_' : s[i];
    r = used.unique(r.substr(0, sjisCut(r, UF_NAME)), "", UF_NAME);
    if (r != s) renamed(opt, n, r);
    return r;
}

void UniflexMaker::file(Node& n, uint32_t num, uint32_t parent)
{
    if (!n.dir) {
        store(n, num, n.data, 1);
        return;
    }
    NameSet used(false);
    Bytes d((n.child.size() + 2) * 16);
    std::vector<uint32_t> nums;
    int links = 2;
    putBe16(&d[0], num);
    d[2] = '.';
    putBe16(&d[16], parent);
    d[18] = d[19] = '.';
    size_t o = 32;
    for (size_t i = 0; i < n.child.size(); ++i, o += 16) {
        Node& c = *n.child[i];
        std::string nm = uniflexName(c, used, opt_);
        nums.push_back(parent == num && num == 1 && nm == ".badblocks" ? 2 : ++used_);
        putBe16(&d[o], nums.back());
        memcpy(&d[o + 2], nm.data(), nm.size());
        links += c.dir;
    }
    store(n, num, d, links);
    for (size_t i = 0; i < n.child.size(); ++i) file(*n.child[i], nums[i], num);
}

static uint32_t countNodes(Node const& n)
{
    uint32_t k = 1;
    for (size_t i = 0; i < n.child.size(); ++i) k += countNodes(*n.child[i]);
    return k;
}

void UniflexMaker::run(Media const& m, Node& root)
{
    uint8_t s[BLK] = { 0 };
    base_ = m.offset;
    uint32_t total = (uint32_t)((disk_.size() - base_) / BLK);
    uint32_t n = std::min(std::max(total / 8, countNodes(root) + 17), 65528u) / 8 + 1;
    root.dir = true;
    bool have = false;
    for (size_t i = 0; i < root.child.size(); ++i) have = have || root.child[i]->name == ".badblocks";
    if (!have) root.add(".badblocks", false);
    if (n * 8 < countNodes(root)) fail("too many files");
    last_ = total - 1;
    next_ = 2 + n;
    if (next_ >= last_) fail("the disk is too small");
    fdns_.assign(n * BLK, 0);
    used_ = 2;
    file(root, 1, 1);
    put(2, &fdns_[0], fdns_.size());

    std::vector<uint32_t> list(1, 0);
    uint32_t nfree = 0;
    for (uint32_t b = last_; b >= next_; --b, ++nfree) {
        if (list.size() == LIST) {
            uint8_t t[BLK] = { 0 };
            for (size_t j = 0; j < list.size(); ++j) putBe24(t + 3 * j, list[j]);
            put(b, t, BLK);
            list.clear();
        }
        list.push_back(b);
    }
    std::string l = utf8ToSjis(opt_.label.empty() ? "disk" : opt_.label);
    uint32_t now = (uint32_t)(Stamp::now().unixTime() - EPOCH1980);
    putBe32(s + 8, now);
    putBe32(s + 12, now);
    putBe16(s + 16, n);
    putBe24(s + 18, last_);
    putBe24(s + 21, nfree);
    putBe16(s + 24, n * 8 - used_);
    memcpy(s + 26, l.data(), sjisCut(l, UF_NAME));
    memcpy(s + 40, l.data(), sjisCut(l, UF_NAME));
    s[58] = s[59] = 1;
    putBe24(s + 60, last_ + 1);
    uint32_t k = std::min<uint32_t>(FREE_FDN, n * 8 - used_);
    s[88] = (uint8_t)k;
    for (uint32_t j = 0; j < k; ++j) putBe16(s + 89 + 2 * j, used_ + k - j);
    s[189] = (uint8_t)list.size();
    for (size_t j = 0; j < list.size(); ++j) putBe24(s + 190 + 3 * j, list[j]);
    put(1, s, BLK);
}

bool customUniflex(Geo const& g, Media& m)
{
    m.geo = g;
    m.offset = g.spt0 ? g.trackPos(1) : 0;
    m.param = 0;
    return true;
}

void makeUniflex(Disk& d, Media const& m, Node& root, MakeOpt const& o) { UniflexMaker(d, o).run(m, root); }
