// dw_disk.h: one virtual drive, a raw image of 256-byte sectors
// SPDX-License-Identifier: Zlib
#pragma once

#include <cstdint>
#include <cstdio>

class DwDrive {
public:
    DwDrive() : fp_(nullptr), ro_(false) { path_[0] = '\0'; }
    ~DwDrive() { close(); }
    DwDrive(DwDrive const&) = delete;
    DwDrive& operator=(DwDrive const&) = delete;

    bool        open(char const* path, bool ro);
    void        close();
    bool        loaded() const { return fp_ != nullptr; }
    bool        read_only() const { return ro_; }
    char const* path() const { return fp_ != nullptr ? path_ : nullptr; }
    uint8_t     read(uint32_t lsn, uint8_t* buf);
    uint8_t     write(uint32_t lsn, uint8_t const* buf);
    void        flush();

private:
    bool seek(uint32_t lsn);

    FILE* fp_;
    bool  ro_;
    char  path_[256];
};
