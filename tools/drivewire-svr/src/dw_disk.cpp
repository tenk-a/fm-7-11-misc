// dw_disk.cpp: one virtual drive, a raw image of 256-byte sectors
// SPDX-License-Identifier: Zlib
#include "dw_disk.h"
#include "dw_defs.h"

#include <cstring>

bool DwDrive::open(char const* path, bool ro)
{
    if (std::strlen(path) >= sizeof path_)
        return false;
    close();
    FILE* fp = ro ? nullptr : std::fopen(path, "r+b");
    if (fp == nullptr) {
        fp = std::fopen(path, "rb");
        ro = true;
    }
    if (fp == nullptr)
        return false;
    fp_ = fp;
    ro_ = ro;
    std::memcpy(path_, path, std::strlen(path) + 1);
    return true;
}

void DwDrive::close()
{
    if (fp_ != nullptr)
        std::fclose(fp_);
    fp_      = nullptr;
    ro_      = false;
    path_[0] = '\0';
}

bool DwDrive::seek(uint32_t lsn)
{
    long long off = (long long)lsn * dw::SECTOR_SIZE;
#ifdef _WIN32
    return _fseeki64(fp_, off, SEEK_SET) == 0;
#else
    return fseeko(fp_, (off_t)off, SEEK_SET) == 0;
#endif
}

uint8_t DwDrive::read(uint32_t lsn, uint8_t* buf)
{
    if (fp_ == nullptr)
        return dw::E_NOTRDY;
    if (!seek(lsn))
        return dw::E_READ;
    if (std::fread(buf, 1, dw::SECTOR_SIZE, fp_) != (size_t)dw::SECTOR_SIZE) {
        std::clearerr(fp_);
        return dw::E_READ;
    }
    return dw::E_OK;
}

uint8_t DwDrive::write(uint32_t lsn, uint8_t const* buf)
{
    if (fp_ == nullptr)
        return dw::E_NOTRDY;
    if (ro_)
        return dw::E_WP;
    if (!seek(lsn))
        return dw::E_WRITE;
    if (std::fwrite(buf, 1, dw::SECTOR_SIZE, fp_) != (size_t)dw::SECTOR_SIZE || std::fflush(fp_) != 0) {
        std::clearerr(fp_);
        return dw::E_WRITE;
    }
    return dw::E_OK;
}

void DwDrive::flush()
{
    if (fp_ != nullptr)
        std::fflush(fp_);
}
