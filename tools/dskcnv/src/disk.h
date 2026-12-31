/* disk.h - a disk in memory, and the image formats that hold one */
#ifndef DSKCNV_DISK_H
#define DSKCNV_DISK_H
#include "util.h"

struct Geo {
    int cyls, heads, spt, bps;
    int spt0, bps0;
    Geo(int c = 0, int h = 0, int s = 0, int b = 0, int s0 = 0, int b0 = 0)
        : cyls(c), heads(h), spt(s), bps(b), spt0(s0), bps0(b0) {}
    bool    valid() const { return cyls > 0; }
    int     tracks() const { return cyls * heads; }
    int     secs(int t) const { return !t && spt0 ? spt0 : spt; }
    int     size(int t) const { return !t && bps0 ? bps0 : bps; }
    int64_t trackPos(int t) const { return t ? (int64_t)secs(0) * size(0) + (int64_t)(t - 1) * spt * bps : 0; }
    int64_t bytes() const { return trackPos(tracks()); }
    bool    hd() const { return spt * bps >= 6000; }
    std::string text() const;
};

enum { SEC_OK = 0, SEC_ERROR = 1, SEC_MISSING = 2 };

class Disk {
public:
    enum { UNIT = 128 };
    Disk() : badCount_(0), dropped_(0), interleave_(1), interleave0_(1) {}

    void     init(Geo const& g, uint8_t fill = 0);
    void     initFlat(int64_t size);
    int64_t  size() const { return (int64_t)data_.size(); }
    int      flag(int64_t pos, size_t n) const;
    int      read(int64_t pos, void* buf, size_t n) const;
    void     write(int64_t pos, void const* buf, size_t n);
    void     setBad(int64_t pos, size_t n, int kind);
    bool     hasBad() const { return !bad_.empty(); }
    int      countBad(int kind) const;
    std::string where(int64_t pos) const;

    void     applyImh(Bytes const& text, std::string const& name, int sectorBytes);

    Bytes                data_;
    std::vector<uint8_t> bad_;
    Geo                  geo_;
    std::string          format_;
    std::string          note_;
    std::string          label_;
    std::string          imhName_;
    int                  badCount_;
    int                  dropped_;
    int                  interleave_;
    int                  interleave0_;
};

struct Imi {
    std::string name, text, imh;
    int         sectorBytes, spt, heads, cyls, imhBytes;
    int64_t     offset;
    Imi() : sectorBytes(0), spt(0), heads(0), cyls(0), imhBytes(0), offset(-1) {}
    void parse(Bytes const& b, std::string const& from);
};

struct ImageFormat {
    char const* name;
    char const* exts;
    char const* desc;
    bool (*load)(Bytes& file, std::string const& path, bool force, Disk& disk);
    void (*save)(Disk const& disk, Bytes& file);
};

extern ImageFormat const g_imageFormats[];
ImageFormat const* findImageFormat(std::string const& name);
bool inflate(uint8_t const* in, size_t inLen, uint8_t* out, size_t outLen);
ImageFormat const* imageFormatByExt(std::string const& path);
Geo  geoBySize(int64_t size);
void openDisk(std::string const& path, std::string const& format, std::string const& imh, std::string const& imiPath, Disk& disk, Imi& imi);
void saveDisk(std::string const& path, ImageFormat const* f, Disk const& disk);
void saveUnformatted(std::string const& path, std::string const& media, std::string const& label);

#endif
