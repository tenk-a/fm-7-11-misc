/* dskcnv - files out of and into disk images, and conversion between the images */
#include <stdlib.h>
#include <string.h>
#include <algorithm>
#include "fs.h"

#define VERSION "0.14"

struct Options {
    MountOpt                 in;
    MakeOpt                  make;
    std::string              command, inFormat, imh, imi, outFormat, outSys, media, dir;
    std::vector<std::string> args;
    bool                     imageDir, skipBad, lower, quiet, text;
    int                      ilv, ilv0;
    Options() : imageDir(false), skipBad(false), lower(false), quiet(false), text(false), ilv(1), ilv0(1) {}
};

static char const s_helpEn[] =
    "dskcnv v" VERSION "  " __DATE__ "\n"
    "files in and out of disk images, and conversion between the images\n"
    "\n"
    "usage:\n"
    "  dskcnv l     [option] IMAGE [PATH ...]  list the files (tree)\n"
    "  dskcnv x     [option] IMAGE [PATH ...]  write the files out\n"
    "  dskcnv t     [option] IMAGE             only check (exit 2: damaged)\n"
    "  dskcnv i     [option] IMAGE             the disk and the file system\n"
    "  dskcnv new   -X SYS -g MEDIA [option] OUTIMAGE [FILE | DIR ...]\n"
    "                                          make an image (one DIR: its contents)\n"
    "  dskcnv conv  [option] IMAGE OUTIMAGE    convert an image\n"
    "  dskcnv media [SYS]                      the systems and their media\n"
    "  dskcnv unformatted [-g 2d|2dd|2hd] [-n NAME] OUT.D77\n"
    "                                          an unformatted D77 (default 2d)\n"
    "  dskcnv h                                this help\n"
    "\n"
    "IMAGE option:\n"
    "  -x SYS    the system: auto dos human os9 flex uniflex fbasic n88\n"
    "  -f FMT    the image format: auto raw d88 dim fdi\n"
    "  -o #      byte offset of the volume, or of a disk with partitions\n"
    "  -p #      partition number (MBR or X68000)\n"
    "  -S #      sector size of a FAT disk without a BPB: 512 | 1024\n"
    "  -b FAT    the FAT: 12 | 16 | 32 | 16le | 16be\n"
    "  -c #      BASIC: sectors per cluster\n"
    "  -t #      BASIC: the track of the cluster 0\n"
    "  -r #      OS-9: the LSN of the directory to use as the root\n"
    "  -k        OS-9 and BASIC: names in Shift-JIS\n"
    "  -L        long file names (FAT)\n"
    "  -w        FLEX and BASIC: whole sectors, do not look for the end of a file\n"
    "  -e IMH    error sector information (default: IMAGE.imh)\n"
    "  -i IMI    image information (default: IMAGE.imi)\n"
    "get option:\n"
    "  -d DIR    output directory\n"
    "  -D        write into a directory named after the image\n"
    "  -l        lower case file names\n"
    "OUTIMAGE option:\n"
    "  -X SYS    the system to make (conv: default the same, disk copied as it is)\n"
    "  -g MEDIA  the media (see dskcnv media), a size: 10M, or the tracks:\n"
    "            CxHxSxB[:SxB]    cylinders x heads x sectors x bytes, track 0\n"
    "            2d256 2d512 2dd256 2dd512 2hd256 2hd512 2hd1024\n"
    "            conv without -X: the tracks of a raw image\n"
    "            dos: fat12[:SIZE]  a FAT12 volume, no partitions (30MB), 320k-32m\n"
    "  -C #      fat12: cluster bytes (512-32k; default the smallest for FAT12)\n"
    "  -F FMT    the image format: raw d88 dim (default: by the extension)\n"
    "  -n NAME   volume name; D88: disk name too\n"
    "  -I #[:#]  D88: sector interleave of the cylinders 1-, and of the cylinder 0\n"
    "            after ':' (default 1)\n"
    "common option:\n"
    "  -a        convert the text files: line ends, and the spaces of FLEX\n"
    "  -s        leave the damaged files out\n"
    "  -q        quiet\n"
    "  @FILE     take more arguments from FILE\n"
    "  :NAME     the option set [NAME] of dskcnv.ini beside dskcnv\n"
    "            (dskcnv : lists them)\n"
    "\n"
    "exit status: 0 ok, 1 error, 2 damaged files found\n";

static char const s_helpJa[] =
    "dskcnv v" VERSION "  " __DATE__ "\n"
    "ディスクイメージのファイルの取り出し、作成、変換\n"
    "\n"
    "使い方:\n"
    "  dskcnv l     [option] IMAGE [PATH ...]  ファイルの一覧 (木)\n"
    "  dskcnv x     [option] IMAGE [PATH ...]  ファイルを取り出す\n"
    "  dskcnv t     [option] IMAGE             検査だけ (壊れていれば 2)\n"
    "  dskcnv i     [option] IMAGE             ディスクとファイルシステム\n"
    "  dskcnv new   -X SYS -g MEDIA [option] OUTIMAGE [FILE | DIR ...]\n"
    "                                          イメージを作る (DIR 1 つ: その中身)\n"
    "  dskcnv conv  [option] IMAGE OUTIMAGE    イメージを変換する\n"
    "  dskcnv media [SYS]                      システムとメディアの一覧\n"
    "  dskcnv unformatted [-g 2d|2dd|2hd] [-n NAME] OUT.D77\n"
    "                                          未フォーマットの D77 (既定 2d)\n"
    "  dskcnv h                                この説明\n"
    "\n"
    "読むイメージ:\n"
    "  -x SYS    システム: auto dos human os9 flex uniflex fbasic n88\n"
    "  -f FMT    イメージの形式: auto raw d88 dim fdi\n"
    "  -o #      ボリュームか、区画のあるディスクの先頭の位置 (バイト)\n"
    "  -p #      区画の番号 (MBR、X68000)\n"
    "  -S #      BPB の無い FAT のセクタの大きさ: 512 | 1024\n"
    "  -b FAT    FAT の種類: 12 | 16 | 32 | 16le | 16be\n"
    "  -c #      BASIC: 1 クラスタのセクタ数\n"
    "  -t #      BASIC: クラスタ 0 のトラック\n"
    "  -r #      OS-9: この LSN のディレクトリをルートにする\n"
    "  -k        OS-9、BASIC: ファイル名を Shift-JIS として扱う\n"
    "  -L        FAT の長いファイル名\n"
    "  -w        FLEX、BASIC: ファイルの終わりで切らず、セクタ単位で出す\n"
    "  -e IMH    エラーセクタ情報 (既定: IMAGE.imh)\n"
    "  -i IMI    イメージ情報 (既定: IMAGE.imi)\n"
    "取り出し:\n"
    "  -d DIR    出力先\n"
    "  -D        イメージの名前のフォルダに取り出す\n"
    "  -l        ファイル名を小文字に\n"
    "作るイメージ:\n"
    "  -X SYS    作るシステム (conv の既定は同じ。ディスクをそのまま写す)\n"
    "  -g MEDIA  メディア (dskcnv media)、大きさ (10M)、トラックの形:\n"
    "            CxHxSxB[:SxB]    シリンダ x 面 x セクタ x バイト、先頭トラック\n"
    "            2d256 2d512 2dd256 2dd512 2hd256 2hd512 2hd1024\n"
    "            -X の無い conv: 生イメージのトラックの形\n"
    "            dos: fat12[:SIZE]  区画の無い FAT12 (既定 30MB)、320k-32m\n"
    "  -C #      fat12: クラスタのバイト数 (512-32k。既定は FAT12 に収まる最小)\n"
    "  -F FMT    イメージの形式: raw d88 dim (既定は拡張子から)\n"
    "  -n NAME   ボリューム名。D88 はディスク名も\n"
    "  -I #[:#]  D88: セクタの並び。':' の後はシリンダ 0 の分 (既定 1)\n"
    "共通:\n"
    "  -a        テキストのファイルの改行と、FLEX の空白を変える\n"
    "  -s        壊れたファイルは書かない\n"
    "  -q        ログを減らす\n"
    "  @FILE     FILE の中身を引数にする\n"
    "  :NAME     dskcnv の隣の dskcnv.ini の [NAME] を引数にする\n"
    "            (dskcnv : で一覧)\n"
    "\n"
    "終了コード: 0 正常、1 エラー、2 壊れたファイルあり\n";

static int s_helpLang;

static void usage(FILE* fp, int code)
{
    if (s_helpLang == 2 || (!s_helpLang && hostJapanese())) hostPuts(fp, s_helpJa);
    else hostPuts(fp, s_helpEn);
    exit(code);
}

static void help() { usage(stderr, 1); }

static std::string commandName(std::string const& c)
{
    static char const* const tbl[][2] = {
        { "l", "ls" }, { "list", "ls" }, { "tree", "ls" }, { "x", "get" }, { "extract", "get" },
        { "t", "test" }, { "check", "test" }, { "i", "info" }, { "h", "help" }, { 0, 0 }
    };
    for (int i = 0; tbl[i][0]; ++i)
        if (c == tbl[i][0]) return tbl[i][1];
    return c;
}

static int64_t number(std::string const& s)
{
    char* e;
    int64_t v = strtoll(s.c_str(), &e, 0);
    if (s.empty() || *e || v < 0) fail("not a number: %s", s.c_str());
    return v;
}

static void parseArgs(std::vector<std::string> const& av, Options& o)
{
    for (size_t i = 0; i < av.size(); ++i) {
        std::string const& a = av[i];
        if (a == "--en" || a == "--ja") {
            s_helpLang = a == "--en" ? 1 : 2;
            continue;
        }
        if (a.size() < 2 || a[0] != '-') {
            if (o.command.empty()) o.command = commandName(lowerAscii(a));
            else o.args.push_back(a);
            continue;
        }
        std::string v = a.substr(2);
        if (strchr("xfopSbctreidXgFnIC", a[1])) {
            if (!v.empty() && (v[0] == ':' || v[0] == '=')) v.erase(0, 1);
            if (v.empty() && i + 1 < av.size()) v = av[++i];
            if (v.empty()) help();
        } else if (!v.empty()) {
            help();
        }
        switch (a[1]) { case 'x':
            o.in.sys = lowerAscii(v);
            if (o.in.forced() && !findFsType(v)) fail("unknown system: %s", v.c_str());
        break; case 'f':
            o.inFormat = lowerAscii(v);
        break; case 'o':
            o.in.offset = number(v);
        break; case 'p':
            o.in.part = (int)number(v);
        break; case 'S':
            o.in.sector = (int)number(v);
        break; case 'b':
            o.in.fatBits = atoi(v.c_str());
            if (o.in.fatBits != 12 && o.in.fatBits != 16 && o.in.fatBits != 32) help();
            if (v == "16le") o.in.fatBe = 0;
            else if (v == "16be") o.in.fatBe = 1;
            else if (v.size() != 2) help();
        break; case 'c':
            o.in.spc = (int)number(v);
            if (o.in.spc < 1 || o.in.spc > 32) help();
        break; case 't':
            o.in.base = (int)number(v);
            if (o.in.base > 16) help();
        break; case 'r':
            o.in.root = (long)number(v);
        break; case 'k':
            o.in.kanji = o.make.kanji = true;
        break; case 'L':
            o.in.longName = o.make.longName = true;
        break; case 'w':
            o.in.whole = true;
        break; case 'e':
            o.imh = v;
        break; case 'i':
            o.imi = v;
        break; case 'd':
            o.dir = v;
        break; case 'D':
            o.imageDir = true;
        break; case 'l':
            o.lower = true;
        break; case 'X':
            o.outSys = lowerAscii(v);
        break; case 'g':
            o.media = lowerAscii(v);
        break; case 'F':
            o.outFormat = v;
        break; case 'n':
            o.make.label = v;
        break; case 'I':
        {
            size_t c = v.find_first_of(":,");
            o.ilv = (int)number(v.substr(0, c));
            o.ilv0 = c == std::string::npos ? 1 : (int)number(v.substr(c + 1));
            if (o.ilv < 1 || o.ilv0 < 1) help();
        }
        break; case 'C':
        {
            std::string n = v;
            int64_t mul = 1;
            if (!n.empty() && (n[n.size() - 1] == 'k' || n[n.size() - 1] == 'K')) {
                n.erase(n.size() - 1);
                mul = 1024;
            }
            o.make.cluster = (unsigned)(number(n) * mul);
        }
        break; case 'a':
            o.text = true;
        break; case 's':
            o.skipBad = true;
        break; case 'q':
            o.quiet = o.make.quiet = true;
        break; default:
            help();
        break; }
    }
    if (o.command.empty()) help();
}

struct Source {
    Disk                        disk;
    std::unique_ptr<FileSystem> fs;
    FsType const*               type;
    Node                        root;
    Source() : type(0) { root.dir = true; }
};

static void setHostNames(Node& dir, bool lower)
{
    std::set<std::string> used;
    for (size_t i = 0; i < dir.child.size(); ++i) {
        Node& n = *dir.child[i];
        std::string s = hostFileName(lower ? lowerAscii(n.name) : n.name);
        n.host = s;
        for (int k = 2; !used.insert(upperAscii(n.host)).second; ++k) n.host = s + strfmt("~%d", k);
        setHostNames(n, lower);
    }
}

static void openSource(std::string const& path, Options& o, Source& s, bool mustMount)
{
    openDisk(path, o.inFormat, o.imh, o.imi, s.disk, o.in.imi);
    s.fs.reset(mountDisk(s.disk, o.in, s.type));
    if (!s.fs.get()) {
        if (mustMount) fail("no known file system in the image: %s", path.c_str());
        return;
    }
    if (!mustMount) return;
    s.fs->scan(s.root);
    setHostNames(s.root, o.lower);
}

static std::vector<std::string> pathArgs(Options const& o)
{
    std::vector<std::string> r;
    for (size_t i = 1; i < o.args.size(); ++i) {
        std::string p = o.args[i];
        std::replace(p.begin(), p.end(), '\\', '/');
        while (!p.empty() && p[p.size() - 1] == '/') p.erase(p.size() - 1);
        while (!p.empty() && p[0] == '/') p.erase(0, 1);
        r.push_back(p);
    }
    return r;
}

static bool wildMatch(char const* p, char const* s)
{
    for (; *p; ++p, ++s) {
        if (*p == '*') {
            while (*p == '*') ++p;
            for (;; ++s) {
                if (wildMatch(p, s)) return true;
                if (!*s) return false;
            }
        }
        if (!*s || (*p != '?' && *p != *s)) return false;
    }
    return !*s;
}

static bool wanted(std::vector<std::string> const& paths, std::string const& path, bool dir)
{
    if (paths.empty()) return true;
    std::string p = upperAscii(path);
    for (size_t i = 0; i < paths.size(); ++i) {
        std::string w = upperAscii(paths[i]);
        if (wildMatch(w.c_str(), p.c_str()) || (p.size() > w.size() && p[w.size()] == '/' && !p.compare(0, w.size(), w))) return true;
        if (dir && w.size() > p.size() && w[p.size()] == '/' && !w.compare(0, p.size(), p)) return true;
    }
    return false;
}

struct Counts {
    int files, damaged, errors;
    Counts() : files(0), damaged(0), errors(0) {}
};

static Bytes flexSpaces(Bytes const& b)
{
    Bytes r;
    for (size_t i = 0; i < b.size(); ++i) {
        if (b[i] == 9 && i + 1 < b.size()) r.insert(r.end(), b[++i], (uint8_t)' ');
        else r.push_back(b[i]);
    }
    return r;
}

static Bytes textConvert(Bytes const& in, bool fromFlex, char const* eol, bool toFlex)
{
    Bytes b = fromFlex ? flexSpaces(in) : in, r;
    size_t col = 0, n = b.size();
    while (n && (b[n - 1] == 0x1A || b[n - 1] == 0)) --n;
    for (size_t i = 0; i < n; ++i) {
        uint8_t c = b[i];
        if (c == '\r' || c == '\n') {
            if (c == '\r' && i + 1 < n && b[i + 1] == '\n') ++i;
            if (toFlex)
                while (!r.empty() && r[r.size() - 1] == ' ' && col) {
                    r.pop_back();
                    --col;
                }
            for (char const* e = eol; *e; ++e) r.push_back((uint8_t)*e);
            col = 0;
        } else if (toFlex && c == '\t') {
            size_t k = 8 - col % 8;
            r.insert(r.end(), k, (uint8_t)' ');
            col += k;
        } else {
            r.push_back(c);
            ++col;
        }
    }
    if (!toFlex) return r;
    Bytes z;
    for (size_t i = 0; i < r.size();) {
        size_t k = i;
        while (k < r.size() && r[k] == ' ' && k - i < 127) ++k;
        if (k - i >= 3) {
            z.push_back(9);
            z.push_back((uint8_t)(k - i));
            i = k;
        } else {
            z.push_back(r[i++]);
        }
    }
    return z;
}

static char const* eolText(Eol e) { return e == EOL_CRLF ? "\r\n" : "\r"; }

#ifdef _WIN32
static char const* const s_hostEol = "\r\n";
#else
static char const* const s_hostEol = "\n";
#endif

static bool isText(Bytes const& b, bool flex) { return looksText(flex ? flexSpaces(b) : b); }

static void listFiles(Source& s, Node& dir, std::string const& rel, int depth, std::vector<std::string> const& paths, bool show, Counts& cnt)
{
    for (size_t i = 0; i < dir.child.size(); ++i) {
        Node& n = *dir.child[i];
        std::string path = rel + n.host;
        if (!wanted(paths, path, n.dir)) continue;
        std::string pad((size_t)depth * 2, ' ');
        if (!n.dir) {
            Bytes data;
            ++cnt.files;
            if (!n.special) s.fs->read(n, data);
        }
        bool bad = n.damage.flags != 0;
        if (bad) ++cnt.damaged;
        if (show) {
            std::string size = n.dir ? "<DIR>" : n.special ? "-" : strfmt("%lld%s", (long long)n.size, n.exact ? " " : "*");
            out("%s%-*s %10s", pad.c_str(), std::max(1, 28 - depth * 2), n.host.c_str(), (size + (n.dir || n.special ? " " : "")).c_str());
            if (n.time.year) out("  %s", n.time.text().c_str());
            if (!n.note.empty()) out("  %s", n.note.c_str());
            if (bad) out("  [DAMAGED: %s]", n.damage.text().c_str());
            out("\n");
        } else if (bad) {
            warn("damaged: %s  %s", path.c_str(), n.damage.text().c_str());
        }
        if (n.dir) listFiles(s, n, path + "/", depth + 1, paths, show, cnt);
    }
}

static void getFiles(Source& s, Options const& o, Node& dir, std::string const& rel, std::string const& outDir, std::vector<std::string> const& paths, Counts& cnt)
{
    for (size_t i = 0; i < dir.child.size(); ++i) {
        Node& n = *dir.child[i];
        std::string path = rel + n.host, full = joinPath(outDir, n.host);
        if (!wanted(paths, path, n.dir)) continue;
        if (n.dir) {
            hostMkdirs(full);
            if (n.damage.flags) {
                ++cnt.damaged;
                warn("damaged: %s  %s", path.c_str(), n.damage.text().c_str());
            }
            getFiles(s, o, n, path + "/", full, paths, cnt);
            hostSetTime(full, n.time);
            continue;
        }
        ++cnt.files;
        if (n.special) {
            if (!o.quiet) warn("skipped (device): %s", path.c_str());
            continue;
        }
        Bytes data;
        s.fs->read(n, data);
        if (n.damage.flags) {
            ++cnt.damaged;
            warn("damaged: %s  %s", path.c_str(), n.damage.text().c_str());
            if (o.skipBad) {
                warn("skipped: %s", path.c_str());
                continue;
            }
        }
        if (o.text && isText(data, s.type->eol == EOL_FLEX)) data = textConvert(data, s.type->eol == EOL_FLEX, s_hostEol, false);
        try {
            hostWrite(full, data);
            hostSetTime(full, n.time);
            if (!o.quiet) out("%s%s\n", full.c_str(), n.damage.flags ? "  (DAMAGED)" : "");
        } catch (Error const& e) {
            warn("%s", e.what());
            ++cnt.errors;
        }
    }
}

static int finish(Source const& s, Options const& o, Counts const& cnt)
{
    if (s.root.damage.flags) warn("damaged: the root directory  %s", s.root.damage.text().c_str());
    if (!o.quiet || cnt.damaged) warn("%d files, %d damaged", cnt.files, cnt.damaged);
    if (o.args.size() > 1 && o.command != "conv" && !cnt.files) fail("no such file in the image");
    if (cnt.errors) return 1;
    return cnt.damaged || s.root.damage.flags ? 2 : 0;
}

static int cmdFiles(Options& o)
{
    Source s;
    Counts cnt;
    bool list = o.command == "ls";
    if (o.args.empty() || (o.command == "test" && o.args.size() > 1)) help();
    openSource(o.args[0], o, s, true);
    std::vector<std::string> paths = pathArgs(o);
    if (o.command == "get") {
        std::string dir = o.dir;
        if (o.imageDir) {
            std::string b = withoutExt(baseName(o.args[0]));
            if (b == baseName(o.args[0])) fail("-D: the image name has no extension: %s", b.c_str());
            dir = joinPath(dir, b);
        }
        if (!dir.empty()) hostMkdirs(dir);
        getFiles(s, o, s.root, "", dir, paths, cnt);
    } else {
        listFiles(s, s.root, "", 0, paths, list, cnt);
    }
    return finish(s, o, cnt);
}

static int cmdInfo(Options& o)
{
    Source s;
    if (o.args.size() != 1) help();
    openSource(o.args[0], o, s, false);
    Disk const& d = s.disk;
    out("image      : %s (%lld bytes)\n", o.args[0].c_str(), (long long)d.size());
    out("format     : %s%s%s\n", d.format_.c_str(), d.note_.empty() ? "" : ", ", d.note_.c_str());
    if (!d.label_.empty()) out("disk name  : %s\n", d.label_.c_str());
    out("tracks     : %s\n", d.geo_.text().c_str());
    if (!d.imhName_.empty()) out("error info : %s: %d error sectors\n", d.imhName_.c_str(), d.badCount_);
    if (d.hasBad() && d.geo_.valid()) out("sectors    : %d error sectors, %d missing\n", d.countBad(SEC_ERROR), d.countBad(SEC_MISSING));
    if (d.dropped_) out("warning    : %d sectors do not fit the tracks and are ignored\n", d.dropped_);
    if (!o.in.imi.name.empty()) out("image info : %s\n%s", o.in.imi.name.c_str(), o.in.imi.text.c_str());
    if (!s.fs.get()) fail("no known file system in the image");
    out("system     : %s\n", s.type->desc);
    s.fs->info();
    if (!s.fs->label().empty() && s.type->name == std::string("dos")) out("volume     : %s\n", s.fs->label().c_str());
    return 0;
}

static int cmdMedia(Options const& o)
{
    for (FsType const* t = g_fsTypes; t->name; ++t) {
        if (!o.args.empty() && t != findFsType(o.args[0])) continue;
        out("%-8s %s\n", t->name, t->desc);
        for (Media const* m = t->media; m->name; ++m) out("    %-8s %-24s %s\n", m->name, m->desc, m->geo.text().c_str());
        if (t->maxFlat) out("    %-8s %-24s\n", "SIZE", "a hard disk volume: 720K, 10M");
    }
    return 0;
}

static struct {
    char const* name;
    Geo         geo;
} const s_presets[] = {
    { "2d256",   Geo(40, 2, 16, 256) },
    { "2d512",   Geo(40, 2, 9, 512) },
    { "2dd256",  Geo(80, 2, 16, 256) },
    { "2dd512",  Geo(80, 2, 9, 512) },
    { "2hd256",  Geo(77, 2, 26, 256) },
    { "2hd512",  Geo(80, 2, 15, 512) },
    { "2hd1024", Geo(77, 2, 8, 1024) },
    { "2hdjp",   Geo(77, 2, 8, 1024) },
    { 0, Geo() }
};

static bool parseGeo(std::string const& s, Geo& g)
{
    int n = 0;
    Geo t;
    size_t k = s.find_first_of(",:");
    std::string a = s.substr(0, k);
    for (int i = 0; s_presets[i].name; ++i)
        if (a == s_presets[i].name) t = s_presets[i].geo;
    if (!t.valid() && (sscanf(a.c_str(), "%dx%dx%dx%d%n", &t.cyls, &t.heads, &t.spt, &t.bps, &n) != 4 || (size_t)n != a.size())) return false;
    if (k != std::string::npos && (sscanf(s.c_str() + k + 1, "%dx%d%n", &t.spt0, &t.bps0, &n) != 2 || k + 1 + n != s.size())) return false;
    if (t.spt0 && (t.spt0 < 1 || t.spt0 > 64 || t.bps0 < 128 || t.bps0 > 8192 || !isPow2((uint32_t)t.bps0))) return false;
    if (t.cyls < 1 || t.cyls > 164 || t.heads < 1 || t.heads > 2 || t.spt < 1 || t.spt > 64 || t.bps < 128 || t.bps > 8192 || !isPow2((uint32_t)t.bps)) return false;
    g = t;
    return true;
}

static Media chooseMedia(FsType const& t, std::string const& name)
{
    Media flat = { "size", Geo(), 0, 0, "" };
    for (Media const* m = t.media; m->name; ++m)
        if (name == m->name) return *m;
    if (!strcmp(t.name, "dos") && name.compare(0, 5, "fat12") == 0) {
        Media f = { "fat12", Geo(), 0, 61479, "FAT12 volume" };
        size_t k = name.size() > 5 && name[5] == ':' ? 6 : 5;
        if (name.size() > k) {
            char* e;
            double v = strtod(name.c_str() + k, &e);
            if (*e == 'k') v *= 1024, ++e;
            else if (*e == 'm') v *= 1024 * 1024, ++e;
            if (*e == 'b') ++e;
            long n = (long)(v / 512);
            if (n == 65536) n = 65535;
            if (*e || e == name.c_str() + k || n < 640 || n > 65535) fail("fat12: the size is 320k-32m: %s", name.c_str());
            f.param = (int)n;
        }
        return f;
    }
    Geo g;
    if (parseGeo(name, g)) {
        Media r = { "custom", g, 0, 0, "" };
        for (Media const* m = t.media; m->name; ++m) {
            Geo const& a = m->geo;
            if (a.cyls == g.cyls && a.heads == g.heads && a.spt == g.spt && a.bps == g.bps && a.spt0 == g.spt0 && a.bps0 == g.bps0) return *m;
        }
        if (!t.custom) fail("%s: only the media of dskcnv media %s", t.name, t.name);
        if (!t.custom(g, r)) fail("%s can't be made on %s", t.name, g.text().c_str());
        return r;
    }
    char* e;
    long long v = strtoll(name.c_str(), &e, 10);
    if (*e == 'k') v *= 1024;
    if (*e == 'm') v *= 1024 * 1024;
    if (*e == 'g') v *= 1024LL * 1024 * 1024;
    if (v < 65536 || !*e || e[1] || !strchr("kmg", *e)) fail("unknown media for %s: %s (see dskcnv media %s)", t.name, name.c_str(), t.name);
    if (v > t.maxFlat) fail(t.maxFlat ? "the size is too large for %s" : "%s has no hard disk volumes", t.name);
    flat.offset = 0;
    flat.param = (int)(v / 512);
    return flat;
}

static void makeDisk(FsType const& t, Media const& m, Node& root, Options const& o, Disk& disk)
{
    if (m.geo.valid()) disk.init(m.geo);
    else disk.initFlat((int64_t)m.param * 512);
    disk.label_ = o.make.label;
    disk.interleave_ = o.ilv;
    disk.interleave0_ = o.ilv0;
    Media k = m;
    if (!m.geo.valid()) k.param = 0;
    MakeOpt mo = o.make;
    mo.fat12 = !strcmp(m.name, "fat12");
    t.make(disk, k, root, mo);
}

static ImageFormat const* outFormat(Options const& o, std::string const& path)
{
    ImageFormat const* f = o.outFormat.empty() ? imageFormatByExt(path) : findImageFormat(o.outFormat);
    if (!f) fail("unknown image format: %s", o.outFormat.c_str());
    if (!f->save) fail("can't write the %s format", f->name);
    return f;
}

static void flatten(Node& dir, Node::List& to, Options const& o, std::string const& rel)
{
    for (size_t i = 0; i < dir.child.size(); ++i) {
        std::unique_ptr<Node> n(std::move(dir.child[i]));
        if (n->dir) {
            if (!o.quiet) warn("no directories on this system, taken out: %s%s/", rel.c_str(), n->name.c_str());
            flatten(*n, to, o, rel + n->name + "/");
        } else {
            to.push_back(std::move(n));
        }
    }
}

static void prepare(Node& root, FsType const& t, Options const& o)
{
    if (!t.flat) return;
    Node::List v;
    flatten(root, v, o, "");
    root.child.swap(v);
}

static void addHost(Node& dir, std::string const& path, FsType const& t, Options const& o)
{
    std::string name = baseName(path);
    if (hostIsDir(path)) {
        Node* n = dir.add(name, true);
        n->time = hostTime(path);
        std::vector<HostEntry> v = hostList(path);
        for (size_t i = 0; i < v.size(); ++i) addHost(*n, joinPath(path, v[i].name), t, o);
        return;
    }
    Node* n = dir.add(name, false);
    if (!hostRead(path, n->data)) fail("can't read: %s", path.c_str());
    n->time = hostTime(path);
    if (o.text && isText(n->data, false)) n->data = textConvert(n->data, false, eolText(t.eol), t.eol == EOL_FLEX);
    n->size = (int64_t)n->data.size();
}

static int cmdNew(Options& o)
{
    if (o.args.empty() || o.media.empty()) help();
    if (o.outSys.empty()) o.outSys = o.in.sys;
    if (o.outSys.empty()) help();
    FsType const* t = findFsType(o.outSys);
    if (!t) fail("unknown system: %s", o.outSys.c_str());
    ImageFormat const* f = outFormat(o, o.args[0]);
    Media m = chooseMedia(*t, o.media);
    Node root;
    Disk disk;
    root.dir = true;
    root.time = Stamp::now();
    for (size_t i = 1; i < o.args.size(); ++i) {
        std::vector<std::string> v = hostGlob(o.args[i]);
        if (v.empty()) fail("no such file: %s", o.args[i].c_str());
        for (size_t k = 0; k < v.size(); ++k) {
            if (o.args.size() == 2 && hostIsDir(v[k]) && v.size() == 1) {
                std::vector<HostEntry> e = hostList(v[k]);
                for (size_t j = 0; j < e.size(); ++j) addHost(root, joinPath(v[k], e[j].name), *t, o);
            } else {
                addHost(root, v[k], *t, o);
            }
        }
    }
    prepare(root, *t, o);
    makeDisk(*t, m, root, o, disk);
    saveDisk(o.args[0], f, disk);
    if (!o.quiet) out("%s: %s, %s\n", o.args[0].c_str(), t->desc, disk.geo_.valid() ? disk.geo_.text().c_str() : strfmt("%lld bytes", (long long)disk.size()).c_str());
    return 0;
}

static void loadFiles(Source& s, Options const& o, Node& dir, std::string const& rel, FsType const& to, Counts& cnt)
{
    Node::List keep;
    bool same = s.type == &to;
    for (size_t i = 0; i < dir.child.size(); ++i) {
        std::unique_ptr<Node> n(std::move(dir.child[i]));
        std::string path = rel + n->name;
        if (n->dir) {
            loadFiles(s, o, *n, path + "/", to, cnt);
            keep.push_back(std::move(n));
            continue;
        }
        ++cnt.files;
        if (n->special) {
            if (!o.quiet) warn("left out (device): %s", path.c_str());
            continue;
        }
        s.fs->read(*n, n->data);
        if (n->damage.flags) {
            ++cnt.damaged;
            warn("damaged: %s  %s", path.c_str(), n->damage.text().c_str());
            if (o.skipBad) continue;
        }
        if (!same) {
            n->kind = KIND_NONE;
            n->attr &= ~(AT_ENCODED | AT_VERIFY);
            bool ff = s.type->eol == EOL_FLEX;
            if (o.text && isText(n->data, ff)) n->data = textConvert(n->data, ff, eolText(to.eol), to.eol == EOL_FLEX);
        }
        keep.push_back(std::move(n));
    }
    dir.child.swap(keep);
}

static Media nearestMedia(FsType const& t, Disk const& d)
{
    Media const* best = 0;
    for (Media const* m = t.media; m->name; ++m) {
        Geo const &a = m->geo, &b = d.geo_;
        if (a.cyls == b.cyls && a.heads == b.heads && a.spt == b.spt && a.bps == b.bps && a.spt0 == b.spt0) return *m;
        if (!best && b.valid() && a.hd() == b.hd() && a.heads == b.heads && (a.cyls > 45) == (b.cyls > 45)) best = m;
    }
    if (!best) fail("give the media with -g (see dskcnv media %s)", t.name);
    return *best;
}

static int cmdConv(Options& o)
{
    Source s;
    Geo g;
    if (o.args.size() != 2) help();
    ImageFormat const* f = outFormat(o, o.args[1]);
    bool geo = !o.media.empty() && o.outSys.empty() && parseGeo(o.media, g);
    bool files = !o.outSys.empty() || (!o.media.empty() && !geo);
    openSource(o.args[0], o, s, files);
    if (!files) {
        Disk& d = s.disk;
        if (geo && g.bytes() != d.size()) fail("%s does not make %lld bytes", g.text().c_str(), (long long)d.size());
        if (geo) d.geo_ = g;
        else if (s.fs.get()) d.geo_ = s.fs->geometry();
        if (!o.make.label.empty()) d.label_ = o.make.label;
        d.interleave_ = o.ilv;
        d.interleave0_ = o.ilv0;
        if (d.dropped_) warn("warning: %d sectors do not fit the tracks and are left out", d.dropped_);
        int bad = d.hasBad() ? d.countBad(SEC_ERROR) : 0, gone = d.hasBad() ? d.countBad(SEC_MISSING) : 0;
        if (bad) warn("warning: %d error sectors", bad);
        if (gone && f->name != std::string("d88")) warn("warning: %d missing sectors are filled", gone);
        saveDisk(o.args[1], f, d);
        if (!o.quiet) out("%s: %s, %s\n", o.args[1].c_str(), f->desc, d.geo_.valid() ? d.geo_.text().c_str() : strfmt("%lld bytes", (long long)d.size()).c_str());
        return 0;
    }
    FsType const* t = o.outSys.empty() ? s.type : findFsType(o.outSys);
    if (!t) fail("unknown system: %s", o.outSys.c_str());
    Media m = o.media.empty() ? nearestMedia(*t, s.disk) : chooseMedia(*t, o.media);
    Counts cnt;
    Disk disk;
    loadFiles(s, o, s.root, "", *t, cnt);
    if (o.make.label.empty()) o.make.label = s.fs->label();
    prepare(s.root, *t, o);
    makeDisk(*t, m, s.root, o, disk);
    saveDisk(o.args[1], f, disk);
    if (!o.quiet) out("%s: %s, %s\n", o.args[1].c_str(), t->desc, disk.geo_.valid() ? disk.geo_.text().c_str() : strfmt("%lld bytes", (long long)disk.size()).c_str());
    return finish(s, o, cnt);
}

int main(int argc, char** argv)
{
    try {
        Options o;
        parseArgs(hostArgs(argc, argv), o);
        std::string const& c = o.command;
        if (c == "ls" || c == "get" || c == "test") return cmdFiles(o);
        if (c == "help") usage(stdout, 0);
        if (c == "info") return cmdInfo(o);
        if (c == "new") return cmdNew(o);
        if (c == "conv") return cmdConv(o);
        if (c == "media") return cmdMedia(o);
        if (c == "unformatted") {
            if (o.args.size() != 1) help();
            saveUnformatted(o.args[0], o.media.empty() ? "2d" : o.media, o.make.label);
            return 0;
        }
        help();
    } catch (std::exception const& e) {
        warn("dskcnv: %s", e.what());
    }
    return 1;
}
