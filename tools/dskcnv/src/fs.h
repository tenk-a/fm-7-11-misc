/* fs.h - the file systems: a tree of files, reading and making */
#ifndef DSKCNV_FS_H
#define DSKCNV_FS_H
#include <memory>
#include <set>
#include "disk.h"

enum { AT_RO = 1, AT_HIDDEN = 2, AT_SYSTEM = 4, AT_ARCHIVE = 8, AT_EXEC = 16, AT_ENCODED = 32, AT_VERIFY = 64 };
enum Kind { KIND_NONE, KIND_ASCII, KIND_BASIC, KIND_MACHINE, KIND_DATA, KIND_RANDOM };
enum { D_SECTOR = 1, D_MISSING = 2, D_CHAIN = 4, D_FAT = 8, D_DIR = 16, D_LOOP = 32 };

struct Damage {
    int                      flags, bad;
    long                     chainAt;
    std::vector<std::string> first;
    Damage() : flags(0), bad(0), chainAt(0) {}
    void sector(Disk const& d, int64_t pos, int flag);
    void chain(long at) { flags |= D_CHAIN; chainAt = at; }
    std::string text() const;
};

struct Node {
    typedef std::vector<std::unique_ptr<Node> > List;
    std::string name, host, note;
    bool        dir, special, exact;
    int         attr;
    Kind        kind;
    Stamp       time;
    int64_t     size;
    uint32_t    key, key2;
    Bytes       data;
    Damage      damage;
    List        child;
    Node() : dir(false), special(false), exact(true), attr(0), kind(KIND_NONE), size(0), key(0), key2(0) {}
    Node* add(std::string const& n, bool isDir);
};

struct MountOpt {
    std::string sys;
    int64_t     offset;
    int         part, sector, fatBits, fatBe, spc, base;
    long        root;
    bool        kanji, longName, whole;
    Imi         imi;
    MountOpt() : offset(-1), part(0), sector(0), fatBits(0), fatBe(-1), spc(0), base(-1), root(-1), kanji(false), longName(false), whole(false) {}
    int64_t at() const { return offset >= 0 ? offset : imi.offset; }
    bool    forced() const { return !sys.empty() && sys != "auto"; }
};

struct MakeOpt {
    std::string label;
    bool        longName, kanji, quiet, fat12;
    unsigned    cluster;
    MakeOpt() : longName(false), kanji(false), quiet(false), fat12(false), cluster(0) {}
};

struct Media {
    char const* name;
    Geo         geo;
    int64_t     offset;
    int         param;
    char const* desc;
};

class FileSystem {
public:
    explicit FileSystem(Disk& d) : disk_(d) {}
    virtual ~FileSystem() {}
    virtual void info() = 0;
    virtual void scan(Node& root) = 0;
    virtual void read(Node& n, Bytes& data) = 0;
    virtual Geo  geometry() const { return disk_.geo_; }
    virtual std::string label() const { return ""; }
protected:
    Disk& disk_;
};

enum Eol { EOL_CRLF, EOL_CR, EOL_FLEX };

struct FsType {
    char const*  name;
    char const*  alias;
    char const*  desc;
    bool         flat;
    Eol          eol;
    FileSystem*  (*mount)(Disk& disk, MountOpt const& opt, int& score);
    void         (*make)(Disk& disk, Media const& media, Node& root, MakeOpt const& opt);
    Media const* media;
    bool         (*custom)(Geo const& geo, Media& media);
    int64_t      maxFlat;
};

extern FsType const g_fsTypes[];
FsType const* findFsType(std::string const& name);
FileSystem* mountDisk(Disk& disk, MountOpt const& opt, FsType const*& type);

#define DECLARE_FS(NAME, media) \
    FileSystem* mount##NAME(Disk&, MountOpt const&, int&); \
    void make##NAME(Disk&, Media const&, Node&, MakeOpt const&); \
    bool custom##NAME(Geo const&, Media&); \
    extern Media const media[]
DECLARE_FS(Dos, g_dosMedia);
DECLARE_FS(Human, g_humanMedia);
DECLARE_FS(Os9, g_os9Media);
DECLARE_FS(Flex, g_flexMedia);
DECLARE_FS(Uniflex, g_uniflexMedia);
DECLARE_FS(Fbasic, g_fbasicMedia);
DECLARE_FS(N88, g_n88Media);

class NameSet {
public:
    explicit NameSet(bool fold) : fold_(fold) {}
    std::string unique(std::string const& stem, std::string const& ext, size_t stemMax);
private:
    bool                  fold_;
    std::set<std::string> used_;
};

void renamed(MakeOpt const& opt, Node const& n, std::string const& to);
std::string unescape(std::string const& s);
bool looksText(Bytes const& b);

#endif
