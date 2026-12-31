/* image.cpp - the image formats: raw, D88, DIM, FDI / HDI, and a zip around them */
#include <ctype.h>
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>
#include <algorithm>
#include <map>
#include "disk.h"

static Geo const s_known[] = {
    Geo(40, 2, 16, 256),
    Geo(80, 2, 16, 256),
    Geo(77, 2, 26, 256),
    Geo(77, 2, 26, 256, 26, 128),
    Geo(77, 2, 15, 512, 26, 128),
    Geo(77, 2, 15, 512, 26, 256),
    Geo(77, 2, 15, 512),
    Geo(77, 2, 8, 1024, 26, 128),
    Geo(40, 1, 16, 256),
    Geo(35, 1, 16, 256),
    Geo(77, 2, 8, 1024),
    Geo(40, 1, 9, 512),
    Geo(40, 2, 9, 512),
    Geo(80, 2, 9, 512),
    Geo(80, 2, 10, 512),
    Geo(80, 2, 15, 512),
    Geo(80, 2, 18, 512),
    Geo(80, 2, 36, 512),
    Geo(80, 2, 9, 1024),
    Geo(35, 1, 18, 256),
    Geo(0, 0, 0, 0)
};

Geo geoBySize(int64_t size)
{
    for (Geo const* g = s_known; g->valid(); ++g)
        if (g->bytes() == size) return *g;
    return Geo();
}

static bool loadRaw(Bytes& file, std::string const&, bool, Disk& disk)
{
    disk.data_.swap(file);
    disk.geo_ = geoBySize(disk.size());
    return true;
}

static void saveRaw(Disk const& disk, Bytes& file) { file = disk.data_; }

enum { D88_HEAD = 0x2B0, D88_TRACKS = 164 };

struct D88Sec {
    uint8_t c, h, r, status;
    size_t  pos, len;
};
typedef std::vector<D88Sec> D88Track;

static bool d88Tracks(Bytes const& f, bool force, std::vector<D88Track>& tr)
{
    if (f.size() < 0x2A0 + 16) return false;
    uint32_t total = le32(&f[0x1C]), first = 0;
    if (total < 0x2A0 || (!force && total > f.size() + 65536)) return false;
    for (int t = 0; t < D88_TRACKS; ++t) {
        uint32_t o = le32(&f[(size_t)(0x20 + t * 4)]);
        if (o && (!first || o < first)) first = o;
        if (first && (uint32_t)(0x20 + t * 4 + 4) >= first) break;
    }
    if (first < 0x2A0 || first > 0x2B0 || first + 16 > f.size()) return false;
    if (f[first + 3] > 7 || le16(&f[first + 4]) > 64) return false;
    tr.assign(D88_TRACKS, D88Track());
    for (uint32_t t = 0; t < D88_TRACKS && 0x20 + t * 4 < first; ++t) {
        size_t o = le32(&f[0x20 + t * 4]);
        unsigned n = 1;
        if (!o) continue;
        for (unsigned i = 0; i < n && o + 16 <= f.size(); ++i) {
            uint8_t const* h = &f[o];
            D88Sec s;
            n = std::min(le16(h + 4), 256u);
            if (!n) break;
            s.c = h[0];
            s.h = h[1];
            s.r = h[2];
            s.status = h[8] == 0x10 ? 0 : h[8];
            s.pos = o + 16;
            s.len = le16(h + 14);
            if (s.pos + s.len > f.size()) break;
            if (s.len) tr[t].push_back(s);
            o = s.pos + s.len;
        }
    }
    return true;
}

template <class T> static T commonest(std::map<T, int> const& m)
{
    T best = T();
    int n = 0;
    for (typename std::map<T, int>::const_iterator i = m.begin(); i != m.end(); ++i)
        if (i->second >= n) {
            n = i->second;
            best = i->first;
        }
    return best;
}

static int foldSides(std::vector<D88Track>& tr)
{
    bool odd = false, even = false, straight = true;
    for (size_t t = 0; t < tr.size(); ++t) {
        if (tr[t].empty()) continue;
        if (t & 1) odd = true;
        else if (t) even = true;
        if (tr[t][0].h != 0 || tr[t][0].c != t) straight = false;
    }
    if (odd && straight) return 1;
    if (odd || !even) return 2;
    for (size_t t = 0; t * 2 < tr.size(); ++t) tr[t] = tr[t * 2];
    tr.resize(tr.size() / 2);
    return 1;
}

static bool loadD88(Bytes& f, std::string const&, bool force, Disk& disk)
{
    std::vector<D88Track> tr;
    if (!d88Tracks(f, force, tr)) return false;
    int heads = foldSides(tr), last = -1;
    std::map<size_t, int> sizes, counts;
    for (size_t t = 0; t < tr.size(); ++t) {
        if (tr[t].empty()) continue;
        last = (int)t;
        if (t) ++sizes[tr[t][0].len];
    }
    if (last < 0) fail("no sectors in the D88 image");
    size_t bps = last ? commonest(sizes) : tr[0][0].len;
    for (size_t t = last ? 1 : 0; t < tr.size(); ++t)
        if (!tr[t].empty() && tr[t][0].len == bps) ++counts[tr[t].size()];
    int spt = (int)commonest(counts);
    int cyls = last / heads + 1;
    if (heads == 2 && bps == 256 && spt == 16 && cyls < 40) cyls = 40;
    if (heads == 2 && bps == 256 && spt == 26 && cyls < 77) cyls = 77;
    Geo g(cyls, heads, spt, (int)bps);
    if (!tr[0].empty() && (tr[0][0].len != bps || (int)tr[0].size() == 26) && ((int)tr[0].size() != spt || tr[0][0].len != bps)) {
        g.spt0 = (int)tr[0].size();
        g.bps0 = (int)tr[0][0].len;
    }
    disk.init(g);
    disk.setBad(0, disk.data_.size(), SEC_MISSING);
    for (int t = 0; t < g.tracks() && t < (int)tr.size(); ++t) {
        int n = g.secs(t), lo = 256, hi = 0;
        size_t size = (size_t)g.size(t);
        for (size_t i = 0; i < tr[(size_t)t].size(); ++i) {
            lo = std::min(lo, (int)tr[(size_t)t][i].r);
            hi = std::max(hi, (int)tr[(size_t)t][i].r);
        }
        int base = lo > n ? n + 1 : lo == 0 && hi < n ? 0 : 1;
        std::vector<int> seen((size_t)n, 0);
        for (size_t i = 0; i < tr[(size_t)t].size(); ++i) {
            D88Sec const& s = tr[(size_t)t][i];
            int k = s.r - base;
            if (k < 0 || k >= n || seen[(size_t)k] == 2) {
                ++disk.dropped_;
                continue;
            }
            int64_t p = g.trackPos(t) + (int64_t)k * (int64_t)size;
            size_t len = std::min(size, s.len);
            memcpy(&disk.data_[(size_t)p], &f[s.pos], len);
            for (size_t u = 0; u < len; u += Disk::UNIT) disk.bad_[((size_t)p + u) / Disk::UNIT] = s.status ? SEC_ERROR : SEC_OK;
            seen[(size_t)k] = s.status ? 1 : 2;
        }
    }
    if (std::count(disk.bad_.begin(), disk.bad_.end(), 0) >= (long)(disk.data_.size() / Disk::UNIT)) disk.bad_.clear();
    std::string nm((char const*)&f[0], 16);
    nm = nm.substr(0, nm.find('\0'));
    disk.label_ = sjisToUtf8((uint8_t const*)nm.data(), nm.size());
    return true;
}

static std::vector<int> slotOrder(int ilv, int secs)
{
    std::vector<int> ord((size_t)secs, -1);
    int slot = 0, step = ((ilv ? ilv : 1) % secs + secs) % secs;
    for (int r = 0; r < secs; ++r) {
        while (ord[(size_t)slot] >= 0) slot = (slot + 1) % secs;
        ord[(size_t)slot] = r;
        slot = (slot + step) % secs;
    }
    return ord;
}

static void saveD88(Disk const& disk, Bytes& file)
{
    Geo const& g = disk.geo_;
    if (!g.valid()) fail("D88: the track layout is unknown (%lld bytes): give it with -gCxHxSxB", (long long)disk.size());
    int step = 3 - g.heads;
    if (g.heads < 1 || g.heads > 2 || g.tracks() * step > D88_TRACKS) fail("D88: too many tracks (%s)", g.text().c_str());
    bool dd = g.cyls > 45;
    file.assign(D88_HEAD, 0);
    std::string nm = utf8ToSjis(disk.label_);
    memcpy(&file[0], nm.data(), sjisCut(nm, 16));
    file[0x1B] = (uint8_t)(g.hd() ? 0x20 : g.heads == 1 ? (dd ? 0x40 : 0x30) : dd ? 0x10 : 0x00);
    for (int t = 0; t < g.tracks(); ++t) {
        size_t size = (size_t)g.size(t), at = file.size();
        int n = 0;
        while ((128u << n) < size) ++n;
        std::vector<int> secs, ord = slotOrder(t < g.heads ? disk.interleave0_ : disk.interleave_, g.secs(t));
        for (size_t k = 0; k < ord.size(); ++k)
            if (disk.flag(g.trackPos(t) + ord[k] * (int64_t)size, size) != SEC_MISSING) secs.push_back(ord[k]);
        if (secs.empty()) continue;
        putLe32(&file[(size_t)(0x20 + 4 * t * step)], (uint32_t)at);
        for (size_t i = 0; i < secs.size(); ++i) {
            uint8_t h[16] = { 0 };
            int64_t p = g.trackPos(t) + secs[i] * (int64_t)size;
            h[0] = (uint8_t)(t / g.heads);
            h[1] = (uint8_t)(t % g.heads);
            h[2] = (uint8_t)(secs[i] + 1);
            h[3] = (uint8_t)n;
            putLe16(h + 4, (unsigned)secs.size());
            h[6] = (uint8_t)(size == 128 ? 0x40 : 0);
            h[8] = (uint8_t)(disk.flag(p, size) == SEC_ERROR ? 0xB0 : 0);
            putLe16(h + 14, (unsigned)size);
            file.insert(file.end(), h, h + 16);
            file.insert(file.end(), disk.data_.begin() + (long)p, disk.data_.begin() + (long)(p + (int64_t)size));
        }
    }
    putLe32(&file[0x1C], (uint32_t)file.size());
}

static struct { int type, bps, spt, tracks; } const s_dim[] = {
    { 0, 1024, 8, 154 }, { 1, 1024, 9, 160 }, { 2, 512, 15, 160 }, { 3, 1024, 9, 160 }, { 9, 512, 18, 160 }
};

static bool loadDim(Bytes& f, std::string const&, bool, Disk& disk)
{
    if (f.size() < 256 || memcmp(&f[0xAB], "DIFC HEADER", 11)) return false;
    size_t k = 0, saved = 0, last = 0;
    while (k < sizeof s_dim / sizeof s_dim[0] && s_dim[k].type != f[0]) ++k;
    if (k == sizeof s_dim / sizeof s_dim[0]) fail("DIM: unknown type %02X", f[0]);
    size_t bpt = (size_t)(s_dim[k].bps * s_dim[k].spt);
    for (size_t t = 0; t < 170; ++t)
        if (f[1 + t]) {
            ++saved;
            last = t + 1;
        }
    size_t ntrk = std::max(last, (size_t)s_dim[k].tracks);
    bool packed = f.size() < 256 + ntrk * bpt;
    if (packed && f.size() < 256 + saved * bpt) fail("DIM: the image is short (%lu bytes)", (unsigned long)f.size());
    disk.init(Geo((int)(ntrk + 1) / 2, 2, s_dim[k].spt, s_dim[k].bps), 0xE5);
    size_t src = 256;
    for (size_t t = 0; t < ntrk; ++t) {
        if (packed && !(t < 170 && f[1 + t])) continue;
        if (src + bpt <= f.size()) memcpy(&disk.data_[t * bpt], &f[src], bpt);
        src += bpt;
    }
    disk.note_ = strfmt("type %02X, %d tracks stored", f[0], (int)saved);
    return true;
}

static void saveDim(Disk const& disk, Bytes& file)
{
    Geo const& g = disk.geo_;
    size_t k = 0;
    while (k < sizeof s_dim / sizeof s_dim[0] && !(g.spt == s_dim[k].spt && g.bps == s_dim[k].bps && g.tracks() == s_dim[k].tracks && !g.spt0)) ++k;
    if (k == sizeof s_dim / sizeof s_dim[0]) fail("DIM: can't hold this disk (%s)", g.text().c_str());
    file.assign(256, 0);
    file[0] = (uint8_t)s_dim[k].type;
    memset(&file[1], 1, (size_t)g.tracks());
    memcpy(&file[0xAB], "DIFC HEADER  ", 13);
    file.insert(file.end(), disk.data_.begin(), disk.data_.end());
}

static bool loadAnex(Bytes& f, std::string const& path, bool force, Disk& disk)
{
    std::string e = extName(path);
    if (f.size() < 256 || (!force && e != "hdi" && e != "fdi")) return false;
    uint32_t head = le32(&f[8]), len = le32(&f[12]);
    uint32_t b = le32(&f[16]), s = le32(&f[20]), h = le32(&f[24]), c = le32(&f[28]);
    if (head < 32 || head > 65536 || head >= f.size()) return false;
    disk.data_.assign(f.begin() + (long)head, f.begin() + (long)std::min<uint64_t>(f.size(), (uint64_t)head + len));
    if (h && h <= 2 && c <= 82 && b >= 128 && b <= 4096 && (uint64_t)b * s * h * c == disk.data_.size()) disk.geo_ = Geo((int)c, (int)h, (int)s, (int)b);
    disk.note_ = strfmt("%u cylinders x %u x %u x %u, header %u bytes", c, h, s, b, head);
    return true;
}

ImageFormat const g_imageFormats[] = {
    { "d88", "d88 d77 d68 88d", "D88 / D77 / D68", loadD88, saveD88 },
    { "dim", "dim", "DIFC DIM (X68000)", loadDim, saveDim },
    { "fdi", "fdi hdi", "Anex86 FDI / HDI", loadAnex, 0 },
    { "raw", "img ima 2d 2dd 2hd dsk xdf hdm hdf hds bin os9 tfd", "sectors in order", loadRaw, saveRaw },
    { 0, 0, 0, 0, 0 }
};

ImageFormat const* findImageFormat(std::string const& name)
{
    std::string n = lowerAscii(name);
    if (n == "d77" || n == "d68") n = "d88";
    if (n == "img" || n == "xdf" || n == "dsk" || n == "sasi" || n == "scsi" || n == "hdf" || n == "hds") n = "raw";
    if (n == "hdi") n = "fdi";
    for (ImageFormat const* f = g_imageFormats; f->name; ++f)
        if (n == f->name) return f;
    return 0;
}

ImageFormat const* imageFormatByExt(std::string const& path)
{
    std::string e = " " + extName(path) + " ";
    for (ImageFormat const* f = g_imageFormats; f->name; ++f)
        if (e.size() > 2 && (" " + std::string(f->exts) + " ").find(e) != std::string::npos) return f;
    return findImageFormat("raw");
}

static std::string trim(std::string const& s)
{
    size_t a = s.find_first_not_of(" \t\r\n"), b = s.find_last_not_of(" \t\r\n");
    return a == std::string::npos ? "" : s.substr(a, b - a + 1);
}

void Imi::parse(Bytes const& b, std::string const& from)
{
    std::string all(b.begin(), b.end()), sect;
    name = from;
    for (size_t p = 0; p < all.size();) {
        size_t e = std::min(all.find('\n', p), all.size());
        std::string ln = all.substr(p, e - p);
        p = e + 1;
        ln = trim(ln.substr(0, ln.find(';')));
        if (ln.empty() || ln[0] == '#') continue;
        text += "    " + ln + "\n";
        if (ln[0] == '[') {
            sect = lowerAscii(ln.substr(1, ln.find(']') - 1));
            continue;
        }
        size_t q = ln.find('=');
        if (q == std::string::npos) continue;
        std::string k = sect + "." + lowerAscii(trim(ln.substr(0, q))), v = trim(ln.substr(q + 1));
        int n = (int)strtol(v.c_str(), 0, 0);
        if (k == "geometry.sector_bytes") sectorBytes = n;
        else if (k == "geometry.sectors_per_track") spt = n;
        else if (k == "geometry.heads") heads = n;
        else if (k == "geometry.cylinders") cyls = n;
        else if (k == "volume.offset") offset = strtoll(v.c_str(), 0, 0);
        else if (k == "imh.file") imh = v;
        else if (k == "imh.sector_bytes") imhBytes = n;
    }
}

static std::string beside(std::string const& img, char const* lower, char const* upper)
{
    std::string s = withoutExt(img);
    if (hostExists(s + lower)) return s + lower;
    if (hostExists(s + upper)) return s + upper;
    return "";
}

static void mustRead(std::string const& path, Bytes& b)
{
    if (!hostRead(path, b)) fail("can't read: %s", path.c_str());
}

struct ZipEntry {
    std::string name;
    unsigned    method;
    uint32_t    packed, size, pos;
    ZipEntry() : method(0), packed(0), size(0), pos(0) {}
};

static Bytes zipGet(Bytes const& f, ZipEntry const& e)
{
    Bytes r(e.size);
    if ((uint64_t)e.pos + 30 > f.size() || le32(&f[e.pos]) != 0x04034B50) fail("zip: bad local header of %s", e.name.c_str());
    uint64_t at = (uint64_t)e.pos + 30 + le16(&f[e.pos + 26]) + le16(&f[e.pos + 28]);
    if (at + e.packed > f.size()) fail("zip: %s is cut", e.name.c_str());
    if (!e.size) return r;
    if (e.method == 0 && e.packed == e.size) memcpy(&r[0], &f[(size_t)at], e.size);
    else if (e.method != 8) fail("zip: %s uses the compression method %u", e.name.c_str(), e.method);
    else if (!inflate(&f[(size_t)at], e.packed, &r[0], e.size)) fail("zip: can't inflate %s", e.name.c_str());
    return r;
}

static bool openZip(Bytes& file, std::string& name, Bytes& imh, Bytes& imi)
{
    if (file.size() < 22 || file[0] != 'P' || file[1] != 'K' || (file[2] != 3 && file[2] != 5)) return false;
    size_t i = file.size() - 22;
    while (i && le32(&file[i]) != 0x06054B50) --i;
    if (le32(&file[i]) != 0x06054B50) fail("no zip central directory: %s", name.c_str());
    size_t p = le32(&file[i + 16]);
    ZipEntry img;
    for (unsigned n = le16(&file[i + 10]); n; --n) {
        ZipEntry e;
        if (p + 46 > file.size() || le32(&file[p]) != 0x02014B50) break;
        size_t nl = le16(&file[p + 28]);
        if (p + 46 + nl > file.size()) break;
        e.method = le16(&file[p + 10]);
        e.packed = le32(&file[p + 20]);
        e.size = le32(&file[p + 24]);
        e.pos = le32(&file[p + 42]);
        e.name.assign(file.begin() + (long)p + 46, file.begin() + (long)(p + 46 + nl));
        p += 46 + nl + le16(&file[p + 30]) + le16(&file[p + 32]);
        std::string x = extName(e.name);
        if (e.name.empty() || e.name[e.name.size() - 1] == '/') continue;
        if (x == "imh") imh = zipGet(file, e);
        else if (x == "imi") imi = zipGet(file, e);
        else if (img.name.empty()) img = e;
    }
    if (img.name.empty()) fail("no image in the zip: %s", name.c_str());
    Bytes b = zipGet(file, img);
    name = baseName(img.name);
    file.swap(b);
    return true;
}

void openDisk(std::string const& path, std::string const& format, std::string const& imhPath, std::string const& imiPath, Disk& disk, Imi& imi)
{
    Bytes file, imh, imiText;
    std::string name = path, imhName = "(in the zip)", imiName = "(in the zip)";
    mustRead(path, file);
    bool zipped = openZip(file, name, imh, imiText);
    if (!imiPath.empty()) imiName = imiPath;
    else if (!zipped) imiName = beside(path, ".imi", ".IMI");
    if (!imiPath.empty() || (!zipped && !imiName.empty())) mustRead(imiName, imiText);
    if (!imiText.empty()) imi.parse(imiText, imiName);

    if (format.empty() || format == "auto") {
        ImageFormat const* f = g_imageFormats;
        while (!f->load(file, name, false, disk)) ++f;
        disk.format_ = f->name;
    } else {
        ImageFormat const* f = findImageFormat(format);
        if (!f) fail("unknown image format: %s", format.c_str());
        if (!f->load(file, name, true, disk)) fail("not a %s image: %s", f->name, path.c_str());
        disk.format_ = f->name;
    }
    if (disk.data_.empty()) fail("the image is empty: %s", path.c_str());
    if (zipped) disk.format_ += " in a zip";
    if (imi.spt > 0 && imi.heads > 0 && imi.sectorBytes > 0) {
        Geo g(imi.cyls, imi.heads, imi.spt, imi.sectorBytes);
        if (g.bytes() == disk.size() && !disk.geo_.valid()) disk.geo_ = g;
    }

    if (!imhPath.empty()) {
        imhName = imhPath;
    } else if (!zipped) {
        imhName = "";
        if (!imi.imh.empty()) imhName = imi.imh.find_first_of("/\\:") == 0 ? imi.imh : joinPath(path.substr(0, path.size() - baseName(path).size()), imi.imh);
        if (imhName.empty() || !hostExists(imhName)) imhName = beside(path, ".imh", ".IMH");
    }
    if (!imhPath.empty() || (!zipped && !imhName.empty())) mustRead(imhName, imh);
    if (!imh.empty()) disk.applyImh(imh, imhName, imi.imhBytes);
}

void saveDisk(std::string const& path, ImageFormat const* f, Disk const& disk)
{
    Bytes file;
    if (!f->save) fail("can't write the %s format", f->name);
    f->save(disk, file);
    hostWrite(path, file);
}

void saveUnformatted(std::string const& path, std::string const& media, std::string const& label)
{
    bool hd = media == "2hd", dd = media == "2dd";
    if (!hd && !dd && media != "2d") fail("unformatted: the media is 2d, 2dd or 2hd: %s", media.c_str());
    int n = hd ? 154 : dd ? D88_TRACKS : 84;
    size_t size = hd ? 0x2000 : 0x1600;
    Bytes file(D88_HEAD + n * size, 0);
    std::string nm = utf8ToSjis(label);
    memcpy(&file[0], nm.data(), sjisCut(nm, 16));
    file[0x1B] = (uint8_t)(hd ? 0x20 : dd ? 0x10 : 0x00);
    putLe32(&file[0x1C], (uint32_t)file.size());
    for (int t = 0; t < n; ++t) putLe32(&file[(size_t)(0x20 + 4 * t)], (uint32_t)(D88_HEAD + t * size));
    hostWrite(path, file);
}
