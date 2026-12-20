// mkfm11dos - make / inspect a bootable MS-DOS disk image for the FM-11 (2HD, 2D)
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <string>
#include <vector>
#include <algorithm>
#include <functional>
#include <filesystem>
#include <sys/stat.h>
#ifdef _WIN32
#include <direct.h>
#define MKDIR(d) _mkdir(d)
#else
#define MKDIR(d) mkdir(d, 0777)
#endif

typedef std::vector<uint8_t> Bytes;

static const int BOOTTRK = 3328;
static const int SEC = 512;
static const int SPC = 2;
static const int RESERVED = 1;
static const int NFATS = 2;
static const int ROOTENT = 112;
static const int ROOTSEC = ROOTENT * 32 / SEC;          // 7
static const int FAT0 = RESERVED;                       // 1
static const int SHIMHEAD = BOOTTRK - 2 * SEC;          // 2304: the part of the shim in the boot track
static const int SHIMTAIL = 26 * 256;                   // 6656: the rest, in physical track 1
static const int SHIMMAX = SHIMHEAD + SHIMTAIL;         // 8960
static int g_psec = 256;                                // the sector size of the tracks after the boot track: 256, 512 or 1024
static int g_img = 1021696;                             // the size of the image
static int g_spt = 13;                                  // the logical (512-byte) sectors per track
static int g_trk = 26 * 256;                            // the bytes of a track after the boot track
static int g_spf = 3;                                   // the sectors of a FAT
static int g_root0 = 7;                                 // the first logical sector of the root
static int g_data0 = 14;                                // the first logical sector of the data
static int g_dataoff = BOOTTRK + 26 * 256;              // the volume's data tracks start here (physical track 2)
static int g_total = 1977;                              // the sectors of the volume (less for a long shim)
static int g_xtrk = 13;                                 // a longer shim: its rest in the last g_xtrk logical sectors, which the BPB leaves out
static int g_shimxmax = SHIMMAX + 13 * SEC;             // the largest shim
static bool g_2d = false;                               // the 2D boot disk: no boot track, logical sector k at k * 512
static const int TOTAL2D = 608;                         // 2D: the volume; then MSBOOT and the shim (cylinders 38, 39)

static void setLayout2d() {
    g_2d = true;
    g_img = 40 * 2 * 16 * 256;
    g_spt = 8;
    g_spf = 1;
    g_root0 = RESERVED + NFATS * g_spf;
    g_data0 = g_root0 + ROOTSEC;
    g_total = TOTAL2D;
    g_xtrk = 0;
    g_shimxmax = SHIMMAX + 5120;
}

static void setLayout(int psec) {
    g_psec = psec;
    g_spt = psec == 256 ? 13 : psec == 512 ? 15 : 16;
    g_trk = psec == 256 ? 26 * 256 : psec == 512 ? 15 * 512 : 8 * 1024;
    g_img = BOOTTRK + 153 * g_trk;
    g_spf = psec == 256 ? 3 : 4;
    g_root0 = RESERVED + NFATS * g_spf;
    g_data0 = g_root0 + ROOTSEC;
    g_dataoff = BOOTTRK + g_trk;
    g_total = 1 + 152 * g_spt;
    g_xtrk = g_spt;
    g_shimxmax = SHIMMAX + 5120;
}

static size_t lbaOff(int k) { return g_2d ? (size_t)k * SEC : k == 0 ? 0 : (size_t)g_dataoff + (size_t)(k - 1) * SEC; }

[[noreturn]] static void die(const std::string& m) { fprintf(stderr, "mkfm11dos: %s\n", m.c_str()); exit(1); }

static struct tm const& now() {
    static time_t const t = time(nullptr);
    static struct tm const l = *localtime(&t);
    return l;
}
static unsigned dosDate() { return ((now().tm_year - 80) << 9) | ((now().tm_mon + 1) << 5) | now().tm_mday; }
static unsigned dosTime() { return (now().tm_hour << 11) | (now().tm_min << 5) | (now().tm_sec / 2); }

static Bytes readFile(const std::string& p) {
    FILE* f = fopen(p.c_str(), "rb");
    if (!f) die("cannot open " + p);
    Bytes b; uint8_t buf[65536]; size_t n;
    while ((n = fread(buf, 1, sizeof buf, f)) > 0) b.insert(b.end(), buf, buf + n);
    fclose(f);
    return b;
}
static void writeFile(const std::string& p, const Bytes& b) {
    FILE* f = fopen(p.c_str(), "wb");
    if (!f) die("cannot write " + p);
    fwrite(b.data(), 1, b.size(), f);
    fclose(f);
}
static void put16(Bytes& b, size_t o, unsigned v) { b[o] = v & 255; b[o + 1] = (v >> 8) & 255; }
static void put32(Bytes& b, size_t o, uint32_t v) { for (int i = 0; i < 4; i++) b[o + i] = (v >> (8 * i)) & 255; }
static unsigned get16(const Bytes& b, size_t o) { return b[o] | (b[o + 1] << 8); }
static uint32_t get32(const Bytes& b, size_t o) { return get16(b, o) | ((uint32_t)get16(b, o + 2) << 16); }

static void patchBpb(Bytes& s) {
    put16(s, 0x0B, SEC);
    s[0x0D] = SPC;
    put16(s, 0x0E, RESERVED);
    s[0x10] = NFATS;
    put16(s, 0x11, ROOTENT);
    put16(s, 0x13, g_total);
    s[0x15] = g_2d ? 0xFD : 0xF9;
    put16(s, 0x16, g_spf);
    put16(s, 0x18, g_spt);
    put16(s, 0x1A, 2);
    put32(s, 0x1C, 0);
    put32(s, 0x20, 0);
    s[0x24] = 0;
    s[0x25] = 0;
    s[0x26] = 0x29;
    put32(s, 0x27, 0x11110011);
    memcpy(&s[0x2B], "FM-11 DOS   ", 11);
    memcpy(&s[0x36], "FAT12   ", 8);
}

struct Entry { std::string name, ext; uint32_t size; unsigned first; uint8_t attr; };

static void dosName(const std::string& path, std::string& n, std::string& e) {
    std::string base = path;
    size_t s = base.find_last_of("/\\");
    if (s != std::string::npos) base = base.substr(s + 1);
    std::string up;
    for (char c : base) up += (char)toupper((unsigned char)c);
    size_t d = up.find('.');
    n = d == std::string::npos ? up : up.substr(0, d);
    e = d == std::string::npos ? "" : up.substr(d + 1);
    if (n.size() > 8 || e.size() > 3) die("not an 8.3 name: " + base);
}

static bool wild(const char* p, const char* s) {
    for (; *p; p++, s++) {
        if (*p == '*') {
            for (p++; ; s++) {
                if (wild(p, s)) return true;
                if (!*s) return false;
            }
        }
        if (!*s || (*p != '?' && toupper((unsigned char)*p) != *s)) return false;
    }
    return !*s;
}

static int cmdBuild(int argc, char** argv) {
    if (argc < 3) die("usage: mkfm11dos build OUT.2hd|OUT.2d\n"
                      "    [--sector512|--sector1024|--2d] [--data] --stage0 F --msboot F --shim F\n"
                      "    [--ro PATTERN]... FILE... [--dir NAME FILE...] [--tree DIR]");
    std::string out = argv[2], stage0, msboot, shim;
    bool data = false;
    std::vector<std::string> ro;                    // 8.3 name patterns (* ?) of the read-only files
    std::vector<std::string> files, fdir;           // fdir[i]: the directory of files[i] ("" = the root)
    std::vector<std::string> dirs;
    std::string curdir;
    for (int i = 3; i < argc; i++) {
        std::string a = argv[i];
        if (a == "--dir" && i + 1 < argc) {
            curdir = argv[++i];
            if (curdir == "-") curdir.clear();
            else if (std::find(dirs.begin(), dirs.end(), curdir) == dirs.end()) dirs.push_back(curdir);
        }
        else if (a == "--tree" && i + 1 < argc) {
            namespace fs = std::filesystem;
            auto up = [](std::string x) { for (auto& c : x) c = (char)toupper((unsigned char)c); return x; };
            std::vector<std::string> rootf, subd;
            for (auto& e : fs::directory_iterator(argv[++i])) {
                if (e.is_directory()) subd.push_back(e.path().string());
                else rootf.push_back(e.path().string());
            }
            auto rank = [&](const std::string& f) {
                std::string n = up(fs::path(f).filename().string());
                return n == "IO.SYS" ? 0 : n == "MSDOS.SYS" ? 1 : n == "COMMAND.COM" ? 2 : 3;
            };
            std::sort(rootf.begin(), rootf.end(), [&](const std::string& x, const std::string& y) {
                int rx = rank(x), ry = rank(y);
                return rx != ry ? rx < ry : up(x) < up(y);
            });
            std::sort(subd.begin(), subd.end());
            for (auto& f : rootf) { files.push_back(f); fdir.push_back(""); }
            for (auto& d : subd) {
                std::string dn = fs::path(d).filename().string();
                if (std::find(dirs.begin(), dirs.end(), dn) == dirs.end()) dirs.push_back(dn);
                std::vector<std::string> sf;
                for (auto& e : fs::directory_iterator(d)) {
                    if (e.is_directory()) die("only one directory level: " + e.path().string());
                    sf.push_back(e.path().string());
                }
                std::sort(sf.begin(), sf.end(), [&](const std::string& x, const std::string& y) { return up(x) < up(y); });
                for (auto& f : sf) { files.push_back(f); fdir.push_back(dn); }
            }
        }
        else if (a == "--sector512") setLayout(512);
        else if (a == "--sector1024") setLayout(1024);
        else if (a == "--2d") setLayout2d();
        else if (a == "--data") data = true;
        else if (a == "--ro" && i + 1 < argc) ro.push_back(argv[++i]);
        else if (a == "--stage0" && i + 1 < argc) stage0 = argv[++i];
        else if (a == "--msboot" && i + 1 < argc) msboot = argv[++i];
        else if (a == "--shim" && i + 1 < argc) shim = argv[++i];
        else if (a[0] == '-') die("unknown option " + a);
        else { files.push_back(a); fdir.push_back(curdir); }
    }
    if (stage0.empty() || msboot.empty() || shim.empty()) die("--stage0, --msboot and --shim are required");
    if (!data && files.size() < 2) die("IO.SYS and MSDOS.SYS are required, in this order");
    Bytes img(g_img, 0);

    Bytes sh = readFile(shim);
    if (sh.size() > (size_t)g_shimxmax) die("the shim is too large");
    if (sh.size() > (size_t)SHIMMAX) g_total -= g_xtrk;

    Bytes s0 = readFile(stage0);
    if (s0.size() > SEC) die("stage 0 is larger than 512 bytes");
    s0.resize(SEC, 0);
    if (s0[0] != 0xEB && s0[0] != 0xE9) die("stage 0 must start with a jump");
    patchBpb(s0);
    s0[0x1FE] = 0x55; s0[0x1FF] = 0xAA;
    Bytes mb = readFile(msboot);
    if (mb.size() == 0x7E00) mb = Bytes(mb.begin() + 0x7C00, mb.end());
    if (mb.size() != SEC) die("MSBOOT: expected the 512-byte sector (or the 32256-byte .BIN)");
    patchBpb(mb);
    memcpy(&img[0], s0.data(), SEC);
    if (g_2d) {
        // MSBOOT in cylinder 38 (sectors 1-2 of 256 bytes), the shim from its sector 4: the 6809 routine (shim + 11520)
        // lands on cylinder 39 head 1 sector 1 of the DOS geometry, where s_boot (fmcon.asm) reads it
        size_t m = (size_t)TOTAL2D * SEC;
        memcpy(&img[m], mb.data(), SEC);
        memcpy(&img[m + 3 * 256], sh.data(), sh.size());
    } else {
        memcpy(&img[SEC], mb.data(), SEC);
        memcpy(&img[2 * SEC], sh.data(), std::min(sh.size(), (size_t)SHIMHEAD));
        if (sh.size() > (size_t)SHIMHEAD) memcpy(&img[BOOTTRK], sh.data() + SHIMHEAD, std::min(sh.size(), (size_t)SHIMMAX) - SHIMHEAD);
        if (sh.size() > (size_t)SHIMMAX) {
            memcpy(&img[lbaOff(g_total)], sh.data() + SHIMMAX, sh.size() - SHIMMAX);
        }
    }

    std::vector<Entry> ents;
    std::vector<unsigned> fat(2 + (g_total - g_data0) / SPC + 2, 0);
    fat[0] = g_2d ? 0xFFD : 0xFF9; fat[1] = 0xFFF;
    unsigned next = 2;
    const unsigned maxClu = 2 + (g_total - g_data0) / SPC;
    auto alloc = [&](const Bytes& d, unsigned& first) {
        unsigned n = (unsigned)((d.size() + SPC * SEC - 1) / (SPC * SEC));
        first = 0;
        if (n == 0) return;
        if (next + n > maxClu) die("the disk is full");
        first = next;
        for (unsigned k = 0; k < n; k++) {
            fat[next + k] = k == n - 1 ? 0xFFF : next + k + 1;
            size_t off = lbaOff(g_data0 + (next + k - 2) * SPC);
            size_t cnt = std::min<size_t>(SPC * SEC, d.size() - (size_t)k * SPC * SEC);
            memcpy(&img[off], &d[(size_t)k * SPC * SEC], cnt);
        }
        next += n;
    };
    const unsigned date = dosDate(), tm = dosTime();
    auto entBytes = [&](const Entry& e, uint8_t* d) {
        memset(d, ' ', 11);
        memcpy(d, e.name.data(), e.name.size());
        memcpy(d + 8, e.ext.data(), e.ext.size());
        d[11] = e.attr;
        memset(d + 12, 0, 20);
        d[22] = tm & 255; d[23] = tm >> 8; d[24] = date & 255; d[25] = date >> 8;
        d[26] = e.first & 255; d[27] = e.first >> 8;
        for (int k = 0; k < 4; k++) d[28 + k] = (e.size >> (8 * k)) & 255;
    };
    std::vector<std::vector<Entry> > dents(dirs.size());
    for (size_t i = 0; i < files.size(); i++) {
        Bytes d = readFile(files[i]);
        Entry e;
        dosName(files[i], e.name, e.ext);
        e.size = (uint32_t)d.size();
        e.attr = (!data && i < 2 && fdir[i].empty()) ? 0x27 : 0x20;
        for (auto& p : ro) {
            if (wild(p.c_str(), (e.ext.empty() ? e.name : e.name + "." + e.ext).c_str())) e.attr |= 0x01;
        }
        alloc(d, e.first);
        if (fdir[i].empty()) ents.push_back(e);
        else dents[std::find(dirs.begin(), dirs.end(), fdir[i]) - dirs.begin()].push_back(e);
    }
    for (size_t k = 0; k < dirs.size(); k++) {
        Entry de;
        dosName(dirs[k], de.name, de.ext);
        de.size = 0; de.attr = 0x10;
        Bytes blk((dents[k].size() + 2) * 32, 0);
        Entry dot = de; dot.name = "."; dot.ext = ""; dot.first = 0;
        Entry dd = de; dd.name = ".."; dd.ext = ""; dd.first = 0;
        unsigned fc = next;                             // the directory's own first cluster (the data is allocated below)
        dot.first = fc;
        entBytes(dot, &blk[0]);
        entBytes(dd, &blk[32]);
        for (size_t j = 0; j < dents[k].size(); j++) entBytes(dents[k][j], &blk[64 + j * 32]);
        unsigned first;
        alloc(blk, first);
        de.first = first;
        ents.push_back(de);
    }
    if (ents.size() > (size_t)ROOTENT) die("too many files");
    if (!data) {
        if (ents.size() < 2 || ents[0].name != "IO" || ents[0].ext != "SYS" || ents[1].name != "MSDOS" || ents[1].ext != "SYS")
            die("the first two files must be IO.SYS and MSDOS.SYS");
        if (ents[0].first != 2) die("IO.SYS must start at the first cluster");
    }
    Bytes f(g_spf * SEC, 0);
    for (unsigned c = 0; c < next; c++) {
        size_t o = c * 3 / 2;
        unsigned v = fat[c];
        if (c & 1) { f[o] = (f[o] & 0x0F) | ((v & 0x0F) << 4); f[o + 1] = v >> 4; }
        else { f[o] = v & 255; f[o + 1] = (f[o + 1] & 0xF0) | (v >> 8); }
    }
    for (int k = 0; k < NFATS; k++) memcpy(&img[lbaOff(FAT0 + k * g_spf)], f.data(), f.size());
    for (size_t i = 0; i < ents.size(); i++) entBytes(ents[i], &img[lbaOff(g_root0) + i * 32]);
    writeFile(out, img);
    printf("%s: %d bytes, %zu files, %u clusters used, shim %zu bytes\n", out.c_str(), g_img, ents.size(), next - 2, sh.size());
    return 0;
}

static int cmdBlank(int argc, char** argv) {
    if (argc < 3) die("usage: mkfm11dos blank OUT.2hd");
    Bytes img(g_img, 0);
    Bytes s0(SEC, 0);
    s0[0] = 0xEB; s0[1] = 0x3C; s0[2] = 0x90;
    memcpy(&s0[3], "FM11DOS ", 8);
    patchBpb(s0);
    s0[0x1FE] = 0x55; s0[0x1FF] = 0xAA;
    memcpy(&img[0], s0.data(), SEC);
    for (int k = 0; k < NFATS; k++) {
        uint8_t* f = &img[lbaOff(FAT0 + k * g_spf)];
        f[0] = 0xF9; f[1] = 0xFF; f[2] = 0xFF;
    }
    writeFile(argv[2], img);
    printf("%s: empty data disk, %d bytes\n", argv[2], g_img);
    return 0;
}

static int cmdBlank2d(int argc, char** argv) {
    if (argc < 3) die("usage: mkfm11dos blank2d OUT.2d [FILE...]");
    const int N = 40 * 2 * 16 * 256;
    Bytes img(N, 0);
    Bytes s0(SEC, 0);
    s0[0] = 0xEB; s0[1] = 0x3C; s0[2] = 0x90;
    memcpy(&s0[3], "FM11DOS ", 8);
    patchBpb(s0);
    s0[0x0D] = 2;
    put16(s0, 0x11, 112);
    put16(s0, 0x13, N / SEC);
    s0[0x15] = 0xFD;
    put16(s0, 0x16, 1);
    put16(s0, 0x18, 8);
    put16(s0, 0x1A, 2);
    s0[0x1FE] = 0x55; s0[0x1FF] = 0xAA;
    memcpy(&img[0], s0.data(), SEC);
    const int data0 = 1 + 2 + ROOTSEC, maxClu = 2 + (N / SEC - data0) / 2;
    std::vector<unsigned> fat(maxClu, 0);
    fat[0] = 0xFFD; fat[1] = 0xFFF;
    unsigned next = 2;
    const unsigned date = dosDate(), tm = dosTime();
    if (argc - 3 > ROOTENT) die("too many files");
    for (int i = 3; i < argc; i++) {
        Bytes d = readFile(argv[i]);
        std::string n, e;
        dosName(argv[i], n, e);
        unsigned cnt = (unsigned)((d.size() + 2 * SEC - 1) / (2 * SEC)), first = cnt ? next : 0;
        if (next + cnt > (unsigned)maxClu) die("the 2D disk is full");
        for (unsigned k = 0; k < cnt; k++) {
            fat[next + k] = k == cnt - 1 ? 0xFFF : next + k + 1;
            memcpy(&img[(size_t)(data0 + (next + k - 2) * 2) * SEC], &d[(size_t)k * 2 * SEC],
                   std::min<size_t>(2 * SEC, d.size() - (size_t)k * 2 * SEC));
        }
        next += cnt;
        uint8_t* p = &img[3 * SEC + (size_t)(i - 3) * 32];
        memset(p, ' ', 11);
        memcpy(p, n.data(), n.size());
        memcpy(p + 8, e.data(), e.size());
        p[11] = 0x20;
        p[22] = tm & 255; p[23] = tm >> 8; p[24] = date & 255; p[25] = date >> 8;
        p[26] = first & 255; p[27] = first >> 8;
        for (int k = 0; k < 4; k++) p[28 + k] = (d.size() >> (8 * k)) & 255;
    }
    Bytes f(SEC, 0);
    for (unsigned c = 0; c < next; c++) {
        size_t o = c * 3 / 2;
        unsigned v = fat[c];
        if (c & 1) { f[o] = (f[o] & 0x0F) | ((v & 0x0F) << 4); f[o + 1] = v >> 4; }
        else { f[o] = v & 255; f[o + 1] = (f[o + 1] & 0xF0) | (v >> 8); }
    }
    for (int k = 0; k < 2; k++) memcpy(&img[(1 + k) * SEC], f.data(), SEC);
    writeFile(argv[2], img);
    printf("%s: 2D data disk, %d bytes, %d files, %u of %d clusters used\n", argv[2], N, argc - 3, next - 2, maxClu - 2);
    return 0;
}

static Bytes loadImage(const std::string& p) {
    Bytes b = readFile(p);
    if (b.size() == 40 * 2 * 16 * 256) { setLayout2d(); return b; }
    setLayout(256);
    if (b.size() != (size_t)g_img) {
        setLayout(512);
        if (b.size() != (size_t)g_img) {
            setLayout(1024);
            if (b.size() != (size_t)g_img) die(p + ": " + std::to_string(b.size()) + " bytes, not an image of this layout");
        }
    }
    return b;
}

static int cmdLs(int argc, char** argv, const char* extractTo) {
    if (argc < 3) die("usage: mkfm11dos ls IMAGE");
    Bytes img = loadImage(argv[2]);
    if (get16(img, 0x0B) != SEC) die("not a disk of this layout (bytes per sector)");
    int spc = img[0x0D], rsv = get16(img, 0x0E), nf = img[0x10], rent = get16(img, 0x11), spf = get16(img, 0x16);
    int root0 = rsv + nf * spf, data0 = root0 + rent * 32 / SEC;
    const uint8_t* fat = &img[lbaOff(rsv)];
    auto chain = [&](unsigned first, uint32_t size, bool isdir) {
        Bytes out;
        unsigned c = first;
        while (c >= 2 && c < 0xFF8 && (isdir || out.size() < size)) {
            size_t off = lbaOff(data0 + (c - 2) * spc);
            out.insert(out.end(), img.begin() + off, img.begin() + off + (size_t)spc * SEC);
            size_t o = c * 3 / 2;
            unsigned v = fat[o] | (fat[o + 1] << 8);
            c = (c & 1) ? v >> 4 : v & 0xFFF;
        }
        if (!isdir) out.resize(size);
        return out;
    };
    if (extractTo) MKDIR(extractTo);
    struct Walk {
        static void run(const std::function<Bytes(unsigned, uint32_t, bool)>& ch, const uint8_t* ents, size_t n, const std::string& pre, const std::string& to, bool ex) {
            for (size_t i = 0; i < n; i++) {
                const uint8_t* d = ents + i * 32;
                if (d[0] == 0) break;
                if (d[0] == 0xE5 || (d[11] & 8) || d[0] == '.') continue;
                std::string nm((const char*)d, 8), e((const char*)d + 8, 3);
                while (!nm.empty() && nm.back() == ' ') nm.pop_back();
                while (!e.empty() && e.back() == ' ') e.pop_back();
                std::string name = e.empty() ? nm : nm + "." + e;
                unsigned first = d[26] | (d[27] << 8);
                uint32_t size = d[28] | (d[29] << 8) | (d[30] << 16) | ((uint32_t)d[31] << 24);
                printf("%-12s %8u  cluster %u  attr %02X\n", (pre + name).c_str(), size, first, d[11]);
                if (d[11] & 0x10) {
                    Bytes sub = ch(first, 0, true);
                    if (ex) MKDIR((to + "/" + name).c_str());
                    run(ch, sub.data(), sub.size() / 32, pre + name + "/", to + "/" + name, ex);
                } else if (ex) {
                    writeFile(to + "/" + name, ch(first, size, false));
                }
            }
        }
    };
    Walk::run(chain, &img[lbaOff(root0)], rent, "", extractTo ? extractTo : "", extractTo != nullptr);
    return 0;
}

static void le16(Bytes& b, unsigned v) { b.push_back(v & 255); b.push_back(v >> 8); }
static void le32(Bytes& b, uint32_t v) { for (int i = 0; i < 4; i++) b.push_back((v >> (8 * i)) & 255); }

static int cmdD77(int argc, char** argv) {
    if (argc < 4) die("usage: mkfm11dos d77 IN.2hd|IN.2d OUT.d77");
    Bytes raw = loadImage(argv[2]);
    std::vector<Bytes> tracks;
    for (int g = 0; g < (g_2d ? 80 : 154); g++) {
        Bytes t;
        int nsec = g_2d ? 16 : g == 0 ? 26 : g_psec == 256 ? 26 : g_psec == 512 ? 15 : 8;
        for (int r = 0; r < nsec; r++) {
            const uint8_t* data; int size, c, h, n, dens;
            if (g_2d) { data = &raw[(size_t)g * 4096 + (size_t)r * 256]; size = 256; c = g / 2; h = g % 2; n = 1; dens = 0; }
            else if (g == 0) { data = &raw[r * 128]; size = 128; c = 0; h = 0; n = 0; dens = 0x40; }
            else { data = &raw[BOOTTRK + (size_t)(g - 1) * g_trk + (size_t)r * g_psec]; size = g_psec; c = g / 2; h = g % 2; n = g_psec == 1024 ? 3 : g_psec == 512 ? 2 : 1; dens = 0; }
            t.push_back(c); t.push_back(h); t.push_back(r + 1); t.push_back(n);
            le16(t, nsec); t.push_back(dens); t.push_back(0); t.push_back(0);
            for (int k = 0; k < 5; k++) t.push_back(0);
            le16(t, size);
            t.insert(t.end(), data, data + size);
        }
        tracks.push_back(t);
    }
    Bytes hdr(0x2B0, 0);
    memcpy(&hdr[0], "FM-11 FDD", 9);
    hdr[0x1B] = g_2d ? 0x00 : 0x20;
    uint32_t pos = 0x2B0;
    for (size_t i = 0; i < tracks.size(); i++) { put32(hdr, 0x20 + 4 * i, pos); pos += (uint32_t)tracks[i].size(); }
    put32(hdr, 0x1C, pos);
    Bytes out = hdr;
    for (auto& t : tracks) out.insert(out.end(), t.begin(), t.end());
    writeFile(argv[3], out);
    printf("%s: D77 image of %s\n", argv[3], argv[2]);
    return 0;
}

int main(int argc, char** argv) {
    if (argc < 2) die("usage: mkfm11dos build|blank|blank2d|d77|ls|extract ...");
    std::string c = argv[1];
    if (c == "build") return cmdBuild(argc, argv);
    if (c == "blank") return cmdBlank(argc, argv);
    if (c == "blank2d") return cmdBlank2d(argc, argv);
    if (c == "d77") return cmdD77(argc, argv);
    if (c == "ls") return cmdLs(argc, argv, nullptr);
    if (c == "extract") { if (argc < 4) die("usage: mkfm11dos extract IMAGE DIR"); return cmdLs(argc, argv, argv[3]); }
    die("unknown command " + c);
}
