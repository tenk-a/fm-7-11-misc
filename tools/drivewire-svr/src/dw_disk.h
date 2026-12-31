// dw_disk.h: one virtual drive, a raw image of 256-byte sectors
// SPDX-License-Identifier: Zlib
#pragma once

#include <cstdint>
#include <cstdio>

class DwDrive {
public:
    enum { PART_RAW = 0, PART_MAX = 99 };

    DwDrive() : fp_(nullptr), ro_(false), base_(0), count_(0), want_(1), seen_(0) { path_[0] = '\0'; }
    ~DwDrive() { close(); }
    DwDrive(DwDrive const&) = delete;
    DwDrive& operator=(DwDrive const&) = delete;

    bool        open(char const* path, bool ro, int part = 1);
    void        close();
    bool        loaded() const { return fp_ != nullptr; }
    bool        read_only() const { return ro_; }
    uint32_t    base() const { return base_; }
    char const* path() const { return fp_ != nullptr ? path_ : nullptr; }
    uint8_t     read(uint32_t lsn, uint8_t* buf);
    uint8_t     write(uint32_t lsn, uint8_t const* buf);
    void        flush();

private:
    struct Geometry {
        uint32_t bytes;
        uint32_t heads;
        uint32_t spt;
    };

    bool seek(uint32_t lsn);
    bool find_volume();
    bool take_part();
    bool part_table(uint32_t s, uint32_t size, uint8_t* b);
    bool dos_part(uint32_t s, uint32_t n, uint32_t size);
    bool dos_volume(uint32_t size);
    bool os9_volume(uint32_t lsn, uint32_t size);
    bool pc98_volume(uint32_t size, Geometry const& g);
    uint32_t image_header(uint32_t size, Geometry* g);

    FILE*    fp_;
    bool     ro_;
    uint32_t base_;
    uint32_t count_;
    int      want_;
    int      seen_;
    char     path_[256];
};
