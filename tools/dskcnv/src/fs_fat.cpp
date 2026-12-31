/* fs_fat.cpp - FAT12/16/32 of MS-DOS and Human68k */
#include <string.h>
#include <algorithm>
#include "fs.h"

struct Bpb {
    int      bps, spc, res, nfats, rootent, media, spt, heads;
    uint32_t tot, spf, rootClu;
    Bpb() : bps(0), spc(0), res(0), nfats(0), rootent(0), media(0), spt(0), heads(0), tot(0), spf(0), rootClu(0) {}
};

enum { FD_FAT, FD_FM11, FD_BOOT, FD_GEN };

static struct FatFloppy {
    bool        human;
    char const* name;
    int         bps, total, spc, nfats, rootent, media, spf, spt, heads;
} const s_fd[] = {
    { false, "2HD",    1024, 1232, 1, 2, 192, 0xFE, 2,  8, 2 },
    { false, "2DD640",  512, 1280, 2, 2, 112, 0xFB, 2,  8, 2 },
    { false, "1D160",   512,  320, 1, 2,  64, 0xFE, 1,  8, 1 },
    { false, "1D180",   512,  360, 1, 2,  64, 0xFC, 2,  9, 1 },
    { false, "2D320",   512,  640, 2, 2, 112, 0xFF, 1,  8, 2 },
    { false, "2D360",   512,  720, 2, 2, 112, 0xFD, 2,  9, 2 },
    { false, "2DD720",  512, 1440, 2, 2, 112, 0xF9, 3,  9, 2 },
    { false, "2HC",     512, 2400, 1, 2, 224, 0xF9, 7, 15, 2 },
    { false, "2HQ",     512, 2880, 1, 2, 224, 0xF0, 9, 18, 2 },
    { false, "2ED",     512, 5760, 2, 2, 240, 0xF0, 9, 36, 2 },
    { true,  "2HD",    1024, 1232, 1, 2, 192, 0xFE, 2,  8, 2 },
    { true,  "2HDE",   1024, 1440, 1, 2, 192, 0xF8, 3,  9, 2 },
    { true,  "2HS",    1024, 1440, 1, 1, 192, 0xFB, 3,  9, 2 },
    { true,  "2HC",     512, 2400, 1, 2, 224, 0xF9, 7, 15, 2 },
    { true,  "2HQ",     512, 2880, 1, 2, 224, 0xF0, 9, 18, 2 },
    { true,  "2DD640",  512, 1280, 2, 2, 112, 0xFB, 2,  8, 2 },
    { true,  "2DD720",  512, 1440, 2, 2, 112, 0xF9, 3,  9, 2 },
    { true,  "2DD800",  512, 1600, 2, 2, 112, 0xE0, 3, 10, 2 },
    { false, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
};

static Bpb bpbOf(FatFloppy const& f)
{
    Bpb b;
    b.bps = f.bps;
    b.spc = f.spc;
    b.res = 1;
    b.nfats = f.nfats;
    b.rootent = f.rootent;
    b.media = f.media;
    b.spt = f.spt;
    b.heads = f.heads;
    b.tot = (uint32_t)f.total;
    b.spf = (uint32_t)f.spf;
    return b;
}

class Fat : public FileSystem {
public:
    Fat(Disk& d, bool human)
        : FileSystem(d), human_(human), longName_(false), be_(human), bits_(0), base_(0), second_(0), root_(0), data_(0), nclu_(0), fatDiff_(0) {}
    void info();
    void scan(Node& root) { scanDir(root, 0, 0); }
    void read(Node& n, Bytes& data);
    std::string label() const { return label_; }
    Geo  geometry() const;
    bool mount(MountOpt const& opt, int& score);

private:
    int64_t  pos(uint32_t lba) const { return second_ && lba ? second_ + (int64_t)(lba - 1) * b_.bps : base_ + (int64_t)lba * b_.bps; }
    uint32_t cluLba(uint32_t c) const { return data_ + (c - 2) * (uint32_t)b_.spc; }
    bool     eoc(uint32_t v) const { return bits_ == 12 ? v >= 0xFF8 : bits_ == 16 ? v >= 0xFFF8 : v >= 0x0FFFFFF8; }
    uint32_t next(uint32_t c, bool& bad) const;
    void     layout(MountOpt const& opt);
    void     loadFat();
    bool     fatIdOk() const;
    bool     ibmBpb(uint8_t const* s);
    bool     sizeBpb(int64_t len, int bps);
    bool     humanBe(uint8_t const* s);
    bool     humanLe(uint8_t const* s);
    bool     humanOk();
    bool     humanTable(MountOpt const& opt);
    bool     mbr(MountOpt const& opt, uint8_t const* s);
    void     chain(uint32_t first, uint32_t need, Bytes& data, Damage& dm) const;
    void     scanDir(Node& dir, uint32_t clu, int depth);

    Bpb                      b_;
    bool                     human_, longName_, be_;
    int                      bits_;
    int64_t                  base_, second_;
    uint32_t                 root_, data_, nclu_;
    Bytes                    fat_;
    std::vector<uint8_t>     fatBad_;
    int                      fatDiff_;
    std::string              kind_, label_;
    std::vector<std::string> parts_;
};

bool Fat::ibmBpb(uint8_t const* s)
{
    Bpb b;
    if (s[0] != 0xEB && s[0] != 0xE9) return false;
    uint32_t t16 = le16(s + 0x13), f16 = le16(s + 0x16);
    b.bps = (int)le16(s + 0x0B);
    b.spc = s[0x0D];
    b.res = (int)le16(s + 0x0E);
    b.nfats = s[0x10];
    b.rootent = (int)le16(s + 0x11);
    b.media = s[0x15];
    b.spt = (int)le16(s + 0x18);
    b.heads = (int)le16(s + 0x1A);
    b.tot = t16 ? t16 : le32(s + 0x20);
    b.spf = f16 ? f16 : le32(s + 0x24);
    if (!f16) b.rootClu = le32(s + 0x2C);
    if (b.bps < 128 || b.bps > 4096 || !isPow2((uint32_t)b.bps) || !isPow2((uint32_t)b.spc) || !b.res || b.nfats < 1 || b.nfats > 4) return false;
    if (b.media < 0xE5 || !b.tot || !b.spf || b.spf > 0x200000) return false;
    b_ = b;
    return true;
}

bool Fat::fatIdOk() const
{
    uint8_t t[4];
    return disk_.read(pos((uint32_t)b_.res), t, 4) != SEC_MISSING && t[0] == b_.media && t[1] == 0xFF && t[2] == 0xFF;
}

bool Fat::sizeBpb(int64_t len, int bps)
{
    for (FatFloppy const* f = s_fd; f->name; ++f) {
        if (f->human != human_ || (bps && f->bps != bps) || (int64_t)f->bps * f->total != len) continue;
        b_ = bpbOf(*f);
        if (!fatIdOk()) continue;
        kind_ = f->name;
        return true;
    }
    return false;
}

bool Fat::humanOk()
{
    Bpb& b = b_;
    if (b.bps < 128 || b.bps > 4096 || !isPow2((uint32_t)b.bps) || !isPow2((uint32_t)b.spc) || b.nfats < 1 || b.nfats > 4) return false;
    if (!b.res || !b.rootent || !b.spf || !b.tot || b.media < 0xE0) return false;
    if (b.tot <= (uint32_t)b.res + (uint32_t)b.nfats * b.spf + (uint32_t)(b.rootent * 32 + b.bps - 1) / (uint32_t)b.bps) return false;
    FatFloppy const* hit = 0;
    for (FatFloppy const* f = s_fd; f->name; ++f)
        if (f->human && f->bps == b.bps && (uint32_t)f->total == b.tot && (!hit || f->media == b.media)) hit = f;
    if (!hit) return true;
    kind_ = hit->name;
    if (!b.spt) {
        b.spt = hit->spt;
        b.heads = 2;
    }
    return true;
}

bool Fat::humanBe(uint8_t const* s)
{
    b_ = Bpb();
    b_.bps = (int)be16(s + 0x12);
    b_.spc = s[0x14];
    b_.nfats = s[0x15];
    b_.res = (int)be16(s + 0x16);
    b_.rootent = (int)be16(s + 0x18);
    b_.media = s[0x1C];
    b_.spf = s[0x1D];
    b_.tot = be16(s + 0x1A);
    if (!b_.tot) b_.tot = be32(s + 0x1E);
    return humanOk();
}

bool Fat::humanLe(uint8_t const* s)
{
    b_ = Bpb();
    b_.bps = (int)le16(s + 0x0B);
    b_.spc = s[0x0D];
    b_.nfats = s[0x10];
    b_.res = (int)le16(s + 0x0E);
    b_.rootent = (int)le16(s + 0x11);
    b_.media = s[0x15];
    b_.spf = s[0x16];
    b_.tot = le16(s + 0x13);
    b_.spt = (int)be16(s + 0x17);
    b_.heads = (int)be16(s + 0x19);
    if (b_.spt < 1 || b_.spt > 255 || b_.heads < 1 || b_.heads > 255) b_.spt = b_.heads = 0;
    return humanOk();
}

bool Fat::mbr(MountOpt const& opt, uint8_t const* s)
{
    static char const types[] = "\x01\x04\x06\x0B\x0C\x0E\x11\x14\x16\x1B\x1C\x1E";
    std::vector<uint32_t> start;
    uint8_t v[512];
    if (s[510] != 0x55 || s[511] != 0xAA) return false;
    for (int i = 0; i < 4; ++i) {
        uint8_t const* p = s + 446 + i * 16;
        if (p[0] && p[0] != 0x80) return false;
        if (!p[4] || !strchr(types, p[4])) continue;
        start.push_back(le32(p + 8));
        parts_.push_back(strfmt("type %02X, sector %u, %u sectors", p[4], le32(p + 8), le32(p + 12)));
    }
    if (start.empty()) return false;
    size_t k = opt.part > 0 ? (size_t)opt.part - 1 : 0;
    if (k >= start.size()) fail("no such partition (%d FAT partitions)", (int)start.size());
    base_ += (int64_t)start[k] * 512;
    if (disk_.read(base_, v, 512) == SEC_MISSING || !ibmBpb(v)) fail("partition %d: no FAT boot sector", (int)k + 1);
    return true;
}

bool Fat::humanTable(MountOpt const& opt)
{
    static int64_t const at[] = { 0x400, 0x800, 0x1000 };
    uint8_t b[512];
    bool scsi = false;
    size_t k = 0;
    int pick = -1;
    std::vector<uint32_t> start;
    if (disk_.read(base_, b, 16) == SEC_OK && !memcmp(b, "X68SCSI1", 8)) scsi = true;
    while (k < 3 && (disk_.read(base_ + at[k], b, 256) == SEC_MISSING || memcmp(b, "X68K", 4))) ++k;
    if (k == 3) return false;
    for (int i = 0; i < 15; ++i) {
        uint8_t const* p = b + 16 + i * 16;
        if (!be32(p + 12)) break;
        if (pick < 0 && !memcmp(p, "Human68k", 8)) pick = i;
        start.push_back(be24(p + 9));
        parts_.push_back(strfmt("%.8s flag %02X, start %u, size %u", (char const*)p, p[8], be24(p + 9), be32(p + 12)));
    }
    if (start.empty()) fail("the Human68k partition table is empty");
    if (opt.part > 0) pick = opt.part - 1;
    if (pick < 0) pick = 0;
    if ((size_t)pick >= start.size()) fail("no such partition (%d Human68k partitions)", (int)start.size());
    int const unit[] = { !scsi && k == 0 ? 256 : 1024, 1024, 512, 256 };
    for (int j = 0; j < 4; ++j) {
        int64_t p = base_ + (int64_t)start[(size_t)pick] * unit[j];
        if (disk_.read(p, b, 512) == SEC_MISSING || !humanBe(b)) continue;
        base_ = p;
        parts_[(size_t)pick] += "  (used)";
        return true;
    }
    fail("partition %d: no Human68k boot sector", pick + 1);
    return false;
}

bool Fat::mount(MountOpt const& opt, int& score)
{
    uint8_t s[512];
    base_ = opt.at() > 0 ? opt.at() : 0;
    longName_ = opt.longName;
    if (disk_.size() < base_ + 512) return false;
    disk_.read(base_, s, sizeof s);
    Geo const& g = disk_.geo_;
    if (!human_ && !base_ && opt.offset < 0 && g.spt0 && !ibmBpb(s)) {
        uint8_t t[512];
        disk_.read(g.trackPos(1), t, sizeof t);
        if (ibmBpb(t)) {
            memcpy(s, t, sizeof s);
            base_ = g.trackPos(1);
        }
    }
    int64_t len = disk_.size() - base_;
    score = 90;
    if (human_) {
        if (s[0] == 0xEB || s[0] == 0xE9) return false;
        if (humanTable(opt)) score = 95;
        else if (s[0] != 0x60 && !opt.forced()) return false;
        else if (!sizeBpb(len, opt.sector) && !((humanBe(s) || humanLe(s)) && (opt.forced() || fatIdOk()))) return false;
    } else if (ibmBpb(s)) {
        if (!base_ && b_.bps == 512 && g.spt0 == 26 && g.bps0 == 128) second_ = g.trackPos(2);
        if (!fatIdOk()) score = 40;
    } else if (sizeBpb(len, opt.sector)) {
        score = 60;
    } else if (!mbr(opt, s)) {
        return false;
    }
    if (opt.part > 0 && parts_.empty()) return false;
    layout(opt);
    if (!nclu_ || (bits_ == 12 && !b_.rootent)) return false;
    loadFat();
    return true;
}

void Fat::layout(MountOpt const& opt)
{
    root_ = (uint32_t)b_.res + (uint32_t)b_.nfats * b_.spf;
    data_ = root_ + ((uint32_t)b_.rootent * 32 + (uint32_t)b_.bps - 1) / (uint32_t)b_.bps;
    nclu_ = b_.tot > data_ ? (b_.tot - data_) / (uint32_t)b_.spc : 0;
    bits_ = nclu_ < 4085 ? 12 : nclu_ < 65525 ? 16 : 32;
    if (bits_ == 32 && b_.rootent) bits_ = 16;
    if (opt.fatBits) bits_ = opt.fatBits;
    if (opt.fatBe >= 0) be_ = opt.fatBe != 0;
    if (b_.spt <= 0) b_.spt = disk_.geo_.valid() ? disk_.geo_.spt : opt.imi.spt;
    if (b_.heads <= 0) b_.heads = disk_.geo_.valid() ? disk_.geo_.heads : opt.imi.heads;
}

void Fat::loadFat()
{
    size_t bps = (size_t)b_.bps;
    Bytes t(bps), u(bps);
    fat_.assign((size_t)b_.spf * bps, 0);
    fatBad_.assign(b_.spf, 0);
    for (uint32_t s = 0; s < b_.spf; ++s) {
        bool got = false;
        for (int k = 0; k < b_.nfats; ++k) {
            int f = disk_.read(pos((uint32_t)(b_.res) + (uint32_t)k * b_.spf + s), &t[0], bps);
            if (f == SEC_OK) {
                if (!got) memcpy(&fat_[s * bps], &t[0], bps);
                else if (memcmp(&fat_[s * bps], &t[0], bps)) ++fatDiff_;
                got = true;
            } else if (!k) {
                u = t;
            }
        }
        if (got) continue;
        fatBad_[s] = 1;
        memcpy(&fat_[s * bps], &u[0], bps);
    }
}

uint32_t Fat::next(uint32_t c, bool& bad) const
{
    size_t o = bits_ == 12 ? c + c / 2 : (size_t)c * (size_t)(bits_ / 8), n = bits_ == 32 ? 4 : 2;
    if (o + n > fat_.size()) return bits_ == 12 ? 0xFFF : bits_ == 16 ? 0xFFFF : 0x0FFFFFFF;
    if (fatBad_[o / (size_t)b_.bps] || fatBad_[(o + n - 1) / (size_t)b_.bps]) bad = true;
    if (bits_ == 32) return le32(&fat_[o]) & 0x0FFFFFFF;
    uint32_t v = bits_ == 16 && be_ ? be16(&fat_[o]) : le16(&fat_[o]);
    return bits_ == 16 ? v : c & 1 ? v >> 4 : v & 0xFFF;
}

void Fat::chain(uint32_t first, uint32_t need, Bytes& data, Damage& dm) const
{
    uint32_t c = first;
    size_t bps = (size_t)b_.bps;
    for (uint32_t n = 0; !need || n < need;) {
        bool badFat = false;
        if (c < 2 || c >= nclu_ + 2) { dm.chain((long)c); break; }
        if (n > nclu_) { dm.flags |= D_LOOP; break; }
        for (uint32_t s = 0; s < (uint32_t)b_.spc; ++s) {
            int64_t p = pos(cluLba(c) + s);
            size_t at = data.size();
            data.resize(at + bps);
            dm.sector(disk_, p, disk_.read(p, &data[at], bps));
        }
        ++n;
        uint32_t v = next(c, badFat);
        if (badFat) dm.flags |= D_FAT;
        if (need && n >= need) break;
        if (eoc(v)) {
            if (need) dm.chain((long)c);
            break;
        }
        if (v < 2 || v >= nclu_ + 2) { dm.chain((long)c); break; }
        c = v;
    }
}

static uint8_t lfnSum(uint8_t const* n)
{
    uint8_t s = 0;
    for (int i = 0; i < 11; ++i) s = (uint8_t)(((s & 1) << 7) + (s >> 1) + n[i]);
    return s;
}

static int const s_lfnAt[13] = { 1, 3, 5, 7, 9, 14, 16, 18, 20, 22, 24, 28, 30 };

static Stamp fatTime(unsigned d, unsigned t)
{
    Stamp s;
    if (!d) return s;
    s.year = 1980 + (int)(d >> 9);
    s.mon = (int)(d >> 5) & 15;
    s.day = (int)d & 31;
    s.hour = (int)(t >> 11);
    s.min = (int)(t >> 5) & 63;
    s.sec = (int)(t & 31) * 2;
    return s;
}

void Fat::scanDir(Node& dir, uint32_t clu, int depth)
{
    Bytes d;
    size_t bps = (size_t)b_.bps;
    Damage dm;
    if (!clu && bits_ != 32) {
        d.resize((data_ - root_) * bps);
        for (uint32_t s = 0; s < data_ - root_; ++s) dm.sector(disk_, pos(root_ + s), disk_.read(pos(root_ + s), &d[s * bps], bps));
    } else {
        chain(clu ? clu : b_.rootClu, 0, d, dm);
    }
    dir.damage = dm;
    if (dm.flags) dir.damage.flags |= D_DIR;
    std::vector<uint16_t> lfn;
    int sum = -1;
    for (size_t o = 0; o + 32 <= d.size() && d[o]; o += 32) {
        uint8_t const* e = &d[o];
        if (e[0] == 0xE5) { sum = -1; continue; }
        if (e[11] == 0x0F) {
            int ord = e[0] & 0x1F;
            if (e[0] & 0x40) {
                lfn.assign((size_t)ord * 13, 0);
                sum = e[13];
            }
            if (sum != e[13] || ord < 1 || (size_t)ord * 13 > lfn.size()) { sum = -1; continue; }
            for (int k = 0; k < 13; ++k) {
                unsigned u = le16(e + s_lfnAt[k]);
                lfn[(size_t)((ord - 1) * 13 + k)] = (uint16_t)(u == 0xFFFF ? 0 : u);
            }
            continue;
        }
        if (e[11] & 0x08) {
            size_t n = 11;
            while (n && e[n - 1] == ' ') --n;
            if (!depth) label_ = sjisToUtf8(e, n);
            sum = -1;
            continue;
        }
        std::string nm;
        for (int i = 0; i < 8 && e[i] != ' '; ++i) nm += (char)(!i && e[0] == 5 ? 0xE5 : e[i]);
        if (human_ && nm.size() == 8) {
            for (int i = 12; i < 22 && e[i]; ++i) nm += (char)e[i];
            while (nm.size() > 8 && nm[nm.size() - 1] == ' ') nm.erase(nm.size() - 1);
        }
        if (e[8] != ' ') {
            nm += '.';
            for (int i = 8; i < 11 && e[i] != ' '; ++i) nm += (char)e[i];
        }
        bool lng = longName_ && sum >= 0 && sum == lfnSum(e);
        sum = -1;
        if (nm == "." || nm == "..") continue;
        Node* n = dir.add(lng ? utf16ToUtf8(&lfn[0], lfn.size()) : sjisToUtf8((uint8_t const*)nm.data(), nm.size()), (e[11] & 0x10) != 0);
        n->attr = (e[11] & 1 ? AT_RO : 0) | (e[11] & 2 ? AT_HIDDEN : 0) | (e[11] & 4 ? AT_SYSTEM : 0) | (e[11] & 0x20 ? AT_ARCHIVE : 0);
        n->time = fatTime(le16(e + 24), le16(e + 22));
        n->key = le16(e + 26) | (bits_ == 32 && !human_ ? (uint32_t)le16(e + 20) << 16 : 0);
        n->size = n->dir ? 0 : (int64_t)le32(e + 28);
        if (n->dir && n->key >= 2 && depth < 32) scanDir(*n, n->key, depth + 1);
    }
}

void Fat::read(Node& n, Bytes& data)
{
    uint32_t cb = (uint32_t)(b_.spc * b_.bps);
    data.clear();
    n.damage = Damage();
    if (n.size) chain(n.key, (uint32_t)((n.size + cb - 1) / cb), data, n.damage);
    if (n.size > disk_.size()) n.size = (int64_t)data.size();
    data.resize((size_t)n.size);
}

Geo Fat::geometry() const
{
    Geo const& g = disk_.geo_;
    if (!base_ && b_.spt > 0 && b_.heads > 0 && b_.heads <= 2 && !g.spt0) {
        Geo h((int)(b_.tot / (uint32_t)(b_.spt * b_.heads)), b_.heads, b_.spt, b_.bps);
        bool fm = b_.media == 0xFD && g.valid() && g.bps == 256;
        if (!fm && h.bytes() == disk_.size()) return h;
    }
    return g;
}

void Fat::info()
{
    for (size_t i = 0; i < parts_.size(); ++i) out("partition %d: %s\n", (int)i + 1, parts_[i].c_str());
    if (base_) out("volume at  : byte %lld\n", (long long)base_);
    if (second_) out("layout     : FM-11 2HD (sector 0 in track 0, 1- from byte %lld)\n", (long long)second_);
    if (human_ && !kind_.empty()) out("media      : %s\n", kind_.c_str());
    out("FAT type   : FAT%d%s, %u clusters of %d sectors\n", bits_, bits_ == 16 && be_ ? " (big-endian)" : "", nclu_, b_.spc);
    out("sector     : %d bytes, %u sectors, media %02X\n", b_.bps, b_.tot, b_.media);
    out("geometry   : %d sectors/track, %d heads\n", b_.spt, b_.heads);
    out("areas      : reserved %d, FATs %d x %u sectors\n", b_.res, b_.nfats, b_.spf);
    out("root       : %d entries at the sector %u, data from the sector %u\n", b_.rootent, root_, data_);
    if (fatDiff_) out("warning    : %d FAT sectors differ between the copies\n", fatDiff_);
}

static FileSystem* mountFat(Disk& d, MountOpt const& opt, int& score, bool human)
{
    std::unique_ptr<Fat> f(new Fat(d, human));
    return f->mount(opt, score) ? f.release() : 0;
}

FileSystem* mountDos(Disk& d, MountOpt const& opt, int& score)   { return mountFat(d, opt, score, false); }
FileSystem* mountHuman(Disk& d, MountOpt const& opt, int& score) { return mountFat(d, opt, score, true); }

Media const g_dosMedia[] = {
    { "2hd",      Geo(77, 2, 8, 1024),          0, FD_FAT,  "1.2M (PC-98)" },
    { "2hc",      Geo(80, 2, 15, 512),          0, FD_FAT,  "1.2M" },
    { "2hq",      Geo(80, 2, 18, 512),          0, FD_FAT,  "1.44M" },
    { "2dd",      Geo(80, 2, 9, 512),           0, FD_FAT,  "720K" },
    { "2dd8",     Geo(80, 2, 8, 512),           0, FD_FAT,  "640K" },
    { "2d",       Geo(40, 2, 9, 512),           0, FD_FAT,  "360K" },
    { "2d8",      Geo(40, 2, 8, 512),           0, FD_FAT,  "320K" },
    { "fm2hd",    Geo(77, 2, 8, 1024),          0, FD_FAT,  "FM-11 2HD" },
    { "fm2hd512", Geo(77, 2, 15, 512),          0, FD_FM11, "FM-11 2HD 512" },
    { "fm2hd256", Geo(77, 2, 26, 256),          0, FD_FM11, "FM-11 2HD 256" },
    { "fm2d",     Geo(40, 2, 16, 256),          0, FD_FM11, "FM-11 2D" },
    { "mb2hd",    Geo(77, 2, 15, 512, 26, 256), 26 * 256, FD_BOOT, "MB-S1 2HD, from track 1" },
    { 0, Geo(), 0, 0, 0 }
};

Media const g_humanMedia[] = {
    { "2hd",   Geo(77, 2, 8, 1024), 0, FD_FAT, "1.2M" },
    { "2hc",   Geo(80, 2, 15, 512), 0, FD_FAT, "1.2M (15 x 512)" },
    { "2hq",   Geo(80, 2, 18, 512), 0, FD_FAT, "1.44M" },
    { "2hde",  Geo(80, 2, 9, 1024), 0, FD_FAT, "1.44M (9 x 1024)" },
    { "2dd",   Geo(80, 2, 9, 512),  0, FD_FAT, "720K" },
    { "2dd8",  Geo(80, 2, 8, 512),  0, FD_FAT, "640K" },
    { 0, Geo(), 0, 0, 0 }
};

class FatMaker {
public:
    FatMaker(Disk& d, bool human, MakeOpt const& opt)
        : disk_(d), human_(human), opt_(opt), base_(0), second_(0), bits_(12), root_(0), data_(0), nclu_(0), clu_(2) {}
    void run(Media const& m, Node& root);

private:
    struct Slot {
        Node const*           node;
        std::string           name, ext;
        std::vector<uint16_t> lng;
        size_t lines() const { return (lng.size() + 12) / 13; }
    };
    int64_t  pos(uint32_t lba) const { return second_ && lba ? second_ + (int64_t)(lba - 1) * b_.bps : base_ + (int64_t)lba * b_.bps; }
    void     plan(Media const& m);
    void     boot();
    void     setFat(uint32_t c, uint32_t v);
    uint32_t alloc(size_t bytes);
    void     put(uint32_t clu, Bytes const& d);
    Slot     slot(Node const& n, NameSet& used) const;
    void     entry(Bytes& d, Slot const& s, uint32_t clu);
    uint32_t fill(Node& dir, bool isRoot, uint32_t parent);

    Disk&          disk_;
    bool           human_;
    MakeOpt const& opt_;
    Bpb            b_;
    int64_t        base_, second_;
    int            bits_;
    uint32_t       root_, data_, nclu_, clu_;
    Bytes          fat_;
};

void FatMaker::plan(Media const& m)
{
    Geo const& g = m.geo;
    b_.res = 1;
    b_.nfats = 2;
    b_.spc = 1;
    if (opt_.cluster && !opt_.fat12) fail("-C is only for -g fat12");
    if (opt_.fat12) {
        b_.bps = 512;
        b_.tot = (uint32_t)(disk_.size() / 512);
        b_.spt = 32;
        b_.heads = 16;
        b_.media = 0xF8;
        b_.rootent = b_.tot * 512u <= 800000u ? 112 : 224;
        if (opt_.cluster) {
            unsigned k = opt_.cluster / 512;
            if (opt_.cluster % 512 || opt_.cluster > 32768 || (k & (k - 1))) fail("bad cluster size %u (a power of 2, 512-32768 bytes)", opt_.cluster);
            b_.spc = (int)k;
        } else {
            while (b_.tot / (uint32_t)b_.spc > 4084) b_.spc *= 2;
        }
    } else if (!g.valid()) {
        b_.bps = 512;
        b_.tot = (uint32_t)(disk_.size() / 512);
        b_.spt = 63;
        b_.heads = 16;
        b_.rootent = 512;
        b_.media = 0xF8;
        while (b_.tot / (uint32_t)b_.spc > (b_.tot > 32768 ? 65000u : 4000u)) b_.spc *= 2;
        if (b_.spc > 64) fail("the disk is too large for FAT16");
    } else if (m.param == FD_FM11) {
        b_.bps = 512;
        b_.spc = 2;
        b_.rootent = 112;
        b_.spt = g.spt * g.bps / 512;
        b_.heads = 2;
        if (g.spt0) second_ = g.trackPos(2);
        b_.tot = (uint32_t)(second_ ? 1 + (g.tracks() - 2) * b_.spt : g.tracks() * b_.spt);
        b_.media = second_ || g.cyls > 42 ? 0xF9 : 0xFD;
    } else if (m.param == FD_BOOT) {
        base_ = m.offset;
        b_.bps = g.bps;
        b_.spt = g.spt;
        b_.heads = 2;
        b_.rootent = g.bps == 1024 ? 192 : 224;
        b_.media = g.bps == 1024 ? 0xFE : 0xF9;
        b_.tot = (uint32_t)((g.tracks() - 1) * g.spt);
    } else if (m.param == FD_GEN) {
        base_ = m.offset;
        b_.bps = std::max(g.bps, 512);
        b_.spt = g.spt * g.bps / b_.bps;
        b_.heads = g.heads;
        b_.rootent = b_.bps == 1024 ? 192 : g.hd() ? 224 : 112;
        b_.spc = g.hd() || b_.bps == 1024 ? 1 : 2;
        b_.media = 0xF0;
        b_.tot = (uint32_t)((g.tracks() - (base_ ? 1 : 0)) * b_.spt);
    } else {
        FatFloppy const* f = s_fd;
        while (f->name && (f->human != human_ || f->bps != g.bps || f->spt != g.spt || f->total != g.tracks() * g.spt)) ++f;
        if (!f->name) fail("no FAT format for this media: %s", g.text().c_str());
        b_ = bpbOf(*f);
    }
    uint32_t rs = ((uint32_t)b_.rootent * 32 + (uint32_t)b_.bps - 1) / (uint32_t)b_.bps;
    while (!b_.spf || (b_.spf * (uint32_t)b_.bps < (nclu_ < 4085 ? ((nclu_ + 2) * 3 + 1) / 2 : (nclu_ + 2) * 2) && !(g.valid() && m.param == FD_FAT))) {
        ++b_.spf;
        nclu_ = (b_.tot - (uint32_t)b_.res - 2 * b_.spf - rs) / (uint32_t)b_.spc;
    }
    root_ = (uint32_t)b_.res + (uint32_t)b_.nfats * b_.spf;
    data_ = root_ + rs;
    nclu_ = (b_.tot - data_) / (uint32_t)b_.spc;
    if (opt_.fat12 && nclu_ > 4084) fail("%u clusters: more than FAT12 has (4084); give a larger -C", (unsigned)nclu_);
    bits_ = nclu_ < 4085 ? 12 : 16;
    fat_.assign(b_.spf * (size_t)b_.bps, 0);
    nclu_ = std::min(nclu_, (uint32_t)(fat_.size() * 8 / (size_t)bits_) - 2);
    fat_[0] = (uint8_t)b_.media;
    fat_[1] = fat_[2] = 0xFF;
    if (bits_ == 16) fat_[3] = 0xFF;
}

void FatMaker::boot()
{
    static uint8_t const code[] = {
        0xFA, 0x31, 0xC0, 0x8E, 0xD8, 0xBE, 0x5C, 0x7C, 0xAC, 0x08, 0xC0, 0x74, 0x09, 0xB4, 0x0E, 0xBB, 0x07, 0x00,
        0xCD, 0x10, 0xEB, 0xF2, 0xF4, 0xEB, 0xFD
    };
    uint8_t s[512] = { 0 };
    if (human_) {
        memcpy(s, "\x60\x20" "DSKCNV  ", 10);
        putBe16(s + 0x12, (unsigned)b_.bps);
        s[0x14] = (uint8_t)b_.spc;
        s[0x15] = (uint8_t)b_.nfats;
        putBe16(s + 0x16, (unsigned)b_.res);
        putBe16(s + 0x18, (unsigned)b_.rootent);
        putBe16(s + 0x1A, b_.tot);
        s[0x1C] = (uint8_t)b_.media;
        s[0x1D] = (uint8_t)b_.spf;
        s[0x22] = 0x60;
        s[0x23] = 0xFE;
        disk_.write(pos(0), s, sizeof s);
        return;
    }
    memcpy(s, "\xEB\x3C\x90" "DSKCNV  ", 11);
    putLe16(s + 0x0B, (unsigned)b_.bps);
    s[0x0D] = (uint8_t)b_.spc;
    putLe16(s + 0x0E, (unsigned)b_.res);
    s[0x10] = (uint8_t)b_.nfats;
    putLe16(s + 0x11, (unsigned)b_.rootent);
    if (b_.tot < 0x10000) putLe16(s + 0x13, b_.tot);
    else putLe32(s + 0x20, b_.tot);
    s[0x15] = (uint8_t)b_.media;
    putLe16(s + 0x16, b_.spf);
    putLe16(s + 0x18, (unsigned)b_.spt);
    putLe16(s + 0x1A, (unsigned)b_.heads);
    if (!disk_.geo_.valid()) s[0x24] = 0x80;
    s[0x26] = 0x29;
    putLe32(s + 0x27, (uint32_t)Stamp::now().unixTime());
    memcpy(s + 0x2B, "NO NAME    ", 11);
    memcpy(s + 0x36, bits_ == 12 ? "FAT12   " : "FAT16   ", 8);
    if (second_ || base_ || disk_.geo_.bps == 256) {
        memcpy(s + 0x3E, "\xFA\xF4\xEB\xFD", 4);
    } else {
        memcpy(s + 0x3E, code, sizeof code);
        memcpy(s + 0x5C, "Not a system disk.\r\n", 20);
    }
    s[510] = 0x55;
    s[511] = 0xAA;
    disk_.write(pos(0), s, sizeof s);
}

void FatMaker::setFat(uint32_t c, uint32_t v)
{
    if (bits_ == 16) {
        putLe16(&fat_[c * 2], v & 0xFFFF);
        return;
    }
    uint8_t* p = &fat_[c + c / 2];
    unsigned w = le16(p);
    putLe16(p, c & 1 ? (w & 0x000F) | (v & 0xFFF) << 4 : (w & 0xF000) | (v & 0xFFF));
}

uint32_t FatMaker::alloc(size_t bytes)
{
    size_t cb = (size_t)(b_.spc * b_.bps);
    uint32_t n = (uint32_t)((bytes + cb - 1) / cb), first = clu_;
    if (!n) return 0;
    if (clu_ + n > nclu_ + 2) fail("the disk is full");
    clu_ += n;
    for (uint32_t c = first; c < clu_; ++c) setFat(c, c + 1 < clu_ ? c + 1 : 0xFFFF);
    return first;
}

void FatMaker::put(uint32_t clu, Bytes const& d)
{
    size_t bps = (size_t)b_.bps;
    uint32_t lba = data_ + (clu - 2) * (uint32_t)b_.spc;
    for (size_t o = 0; o < d.size(); o += bps) disk_.write(pos(lba++), &d[o], std::min(bps, d.size() - o));
}

static std::string cleanName(std::string const& s, bool human)
{
    std::string r;
    for (size_t i = 0; i < s.size(); ++i) {
        unsigned c = (unsigned char)s[i];
        if (sjisLead((int)c) && i + 1 < s.size()) {
            r += s[i];
            r += s[++i];
        } else if (c < 0x20 || c == 0x7F || strchr(human ? "\"'/:;<=>[\\]|*?," : "\"*+,/:;<=>?[\\]|.", (int)c)) {
            r += '_';
        } else if (c != ' ') {
            r += (char)(!human && c >= 'a' && c <= 'z' ? c - 32 : c);
        }
    }
    return r;
}

FatMaker::Slot FatMaker::slot(Node const& n, NameSet& used) const
{
    Slot s;
    bool lost = false;
    std::string sj = utf8ToSjis(n.name, &lost);
    size_t dot = sj.rfind('.'), max = human_ ? 18 : 8;
    if (dot == 0 || (human_ && dot != std::string::npos && sj.size() - dot - 1 > 3)) dot = std::string::npos;
    std::string stem = cleanName(sj.substr(0, dot), human_);
    std::string ext = dot == std::string::npos ? "" : cleanName(sj.substr(dot + 1), human_);
    stem = stem.substr(0, sjisCut(stem, max));
    s.ext = ext.substr(0, sjisCut(ext, 3));
    if (stem.empty()) stem = "_";
    std::string tail = s.ext.empty() ? "" : "." + s.ext;
    s.name = used.unique(stem, tail, max);
    s.node = &n;
    std::string full = s.name + tail;
    bool changed = lost || cmpNoCase(full, sj) != 0;
    if (opt_.longName && !human_ && (changed || full != sj)) s.lng = utf8ToUtf16(n.name);
    else if (changed) renamed(opt_, n, full);
    return s;
}

void FatMaker::entry(Bytes& d, Slot const& s, uint32_t clu)
{
    uint8_t e[32] = { 0 };
    Node const& n = *s.node;
    memset(e, ' ', 11);
    memcpy(e, s.name.data(), std::min<size_t>(8, s.name.size()));
    if (s.name.size() > 8) memcpy(e + 12, s.name.data() + 8, s.name.size() - 8);
    memcpy(e + 8, s.ext.data(), s.ext.size());
    if (e[0] == 0xE5) e[0] = 5;
    e[11] = (uint8_t)((n.dir ? 0x10 : 0x20) | (n.attr & AT_RO ? 1 : 0) | (n.attr & AT_HIDDEN ? 2 : 0) | (n.attr & AT_SYSTEM ? 4 : 0));
    Stamp t = n.time.valid() && n.time.year >= 1980 && n.time.year < 2108 ? n.time : Stamp::now();
    putLe16(e + 22, (unsigned)(t.hour << 11 | t.min << 5 | std::min(t.sec, 59) / 2));
    putLe16(e + 24, (unsigned)((t.year - 1980) << 9 | t.mon << 5 | t.day));
    putLe16(e + 26, clu);
    putLe32(e + 28, n.dir ? 0 : (uint32_t)n.data.size());
    for (size_t k = s.lines(); k; --k) {
        uint8_t l[32] = { 0 };
        l[0] = (uint8_t)(k | (k == s.lines() ? 0x40 : 0));
        l[11] = 0x0F;
        l[13] = lfnSum(e);
        for (size_t i = 0; i < 13; ++i) {
            size_t at = (k - 1) * 13 + i;
            putLe16(l + s_lfnAt[i], at < s.lng.size() ? s.lng[at] : at == s.lng.size() ? 0 : 0xFFFF);
        }
        d.insert(d.end(), l, l + 32);
    }
    d.insert(d.end(), e, e + 32);
}

uint32_t FatMaker::fill(Node& dir, bool isRoot, uint32_t parent)
{
    std::vector<Slot> slots;
    NameSet used(!human_);
    size_t cnt = 3;
    uint32_t self = 0;
    Bytes d;
    for (size_t i = 0; i < dir.child.size(); ++i) {
        slots.push_back(slot(*dir.child[i], used));
        cnt += 1 + slots.back().lines();
    }
    if (!isRoot) {
        Node dot;
        Slot s;
        self = alloc(cnt * 32);
        dot.dir = true;
        dot.time = dir.time;
        s.node = &dot;
        s.name = ".";
        entry(d, s, self);
        s.name = "..";
        entry(d, s, parent);
    } else if (!opt_.label.empty()) {
        std::string l = utf8ToSjis(upperAscii(opt_.label));
        Node vol;
        Slot s;
        l = l.substr(0, sjisCut(l, 11));
        l.resize(11, ' ');
        s.node = &vol;
        s.name = l.substr(0, 8);
        s.ext = l.substr(8);
        entry(d, s, 0);
        d[d.size() - 32 + 11] = 0x08;
    }
    for (size_t i = 0; i < slots.size(); ++i) {
        Node& n = *dir.child[i];
        uint32_t c;
        if (n.dir) {
            c = fill(n, false, self);
        } else {
            c = alloc(n.data.size());
            if (c) put(c, n.data);
        }
        entry(d, slots[i], c);
    }
    if (!isRoot) {
        put(self, d);
        return self;
    }
    if (d.size() > (size_t)b_.rootent * 32) fail("the root directory is full (%d entries)", b_.rootent);
    size_t bps = (size_t)b_.bps;
    for (size_t o = 0; o < d.size(); o += bps) disk_.write(pos(root_ + (uint32_t)(o / bps)), &d[o], std::min(bps, d.size() - o));
    return 0;
}

void FatMaker::run(Media const& m, Node& root)
{
    size_t bps;
    plan(m);
    boot();
    fill(root, true, 0);
    bps = (size_t)b_.bps;
    for (int k = 0; k < b_.nfats; ++k)
        for (uint32_t s = 0; s < b_.spf; ++s) disk_.write(pos((uint32_t)b_.res + (uint32_t)k * b_.spf + s), &fat_[s * bps], bps);
}

static bool customFat(Geo const& g, Media& m, bool human)
{
    if (g.bps > 1024 || (g.spt * g.bps) % std::max(g.bps, 512) || (human && g.spt0)) return false;
    m.geo = g;
    m.offset = g.spt0 ? g.trackPos(1) : 0;
    m.param = FD_GEN;
    return true;
}

bool customDos(Geo const& g, Media& m)   { return customFat(g, m, false); }
bool customHuman(Geo const& g, Media& m) { return customFat(g, m, true); }

void makeDos(Disk& d, Media const& m, Node& root, MakeOpt const& o)   { FatMaker(d, false, o).run(m, root); }
void makeHuman(Disk& d, Media const& m, Node& root, MakeOpt const& o) { FatMaker(d, true, o).run(m, root); }
