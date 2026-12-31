// dw_disk.cpp: one virtual drive, a raw image of 256-byte sectors
// SPDX-License-Identifier: Zlib
#include "dw_disk.h"
#include "dw_defs.h"

#include <cstring>

namespace {
enum { FM11_HD_BOOT = 32, PART_TABLE = 446, PART_SIZE = 16, MAX_LOGICAL = 64, PC98_PARTS = 16, PC98_ENTRY = 32, MAX_CYL = 16384 };

uint32_t be24(uint8_t const* p) { return ((uint32_t)p[0] << 16) | ((uint32_t)p[1] << 8) | p[2]; }
uint32_t le32(uint8_t const* p) { return p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }
uint32_t le16(uint8_t const* p) { return p[0] | ((uint32_t)p[1] << 8); }
bool     pow2(uint32_t n) { return n != 0 && (n & (n - 1)) == 0; }
bool     fat_type(uint8_t t) { return t == 0x01 || t == 0x04 || t == 0x06 || t == 0x0B || t == 0x0C || t == 0x0E; }
bool     ext_type(uint8_t t) { return t == 0x05 || t == 0x0F; }

bool fat_boot(uint8_t const* p)
{
    uint32_t n = le16(p + 11);
    return (p[0] == 0xEB || p[0] == 0xE9) && pow2(n) && n >= 256 && n <= 4096 && pow2(p[13]) && (p[16] == 1 || p[16] == 2);
}

bool dos_boot(uint8_t const* p) { return fat_boot(p) && le16(p + 11) == 512; }
}

bool DwDrive::open(char const* path, bool ro, int part)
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
    want_ = part;
    seen_ = 0;
    if (part != PART_RAW && !find_volume()) {
        close();
        return false;
    }
    return true;
}

void DwDrive::close()
{
    if (fp_ != nullptr)
        std::fclose(fp_);
    fp_      = nullptr;
    ro_      = false;
    base_    = 0;
    count_   = 0;
    path_[0] = '\0';
}

bool DwDrive::take_part() { return ++seen_ == want_; }

bool DwDrive::part_table(uint32_t s, uint32_t size, uint8_t* b)
{
    return s < size / 2 && read(s * 2, b) == dw::E_OK && read(s * 2 + 1, b + dw::SECTOR_SIZE) == dw::E_OK
        && !dos_boot(b) && b[510] == 0x55 && b[511] == 0xAA;
}

bool DwDrive::dos_part(uint32_t s, uint32_t n, uint32_t size)
{
    uint8_t v[dw::SECTOR_SIZE];
    if (s == 0 || n == 0 || s >= size / 2 || n > size / 2 - s)
        return false;
    if (read(s * 2, v) != dw::E_OK || !dos_boot(v) || !take_part())
        return false;
    base_ += s * 2;
    count_ = n * 2;
    return true;
}

bool DwDrive::dos_volume(uint32_t size)
{
    uint8_t  b[2 * dw::SECTOR_SIZE];
    uint32_t ext = 0;
    if (!part_table(0, size, b))
        return false;
    for (uint8_t const* e = b + PART_TABLE; e < b + PART_TABLE + 4 * PART_SIZE; e += PART_SIZE) {
        if (fat_type(e[4]) && dos_part(le32(e + 8), le32(e + 12), size))
            return true;
        if (ext_type(e[4]) && ext == 0)
            ext = le32(e + 8);
    }
    if (ext == 0)
        return false;
    uint32_t s = ext;
    for (int i = 0; i < MAX_LOGICAL && part_table(s, size, b); ++i) {
        uint8_t const* e = b + PART_TABLE;
        if (fat_type(e[4]) && le32(e + 8) < size / 2 && dos_part(s + le32(e + 8), le32(e + 12), size))
            return true;
        e += PART_SIZE;
        if (!ext_type(e[4]) || le32(e + 8) == 0 || le32(e + 8) >= size / 2)
            return false;
        s = ext + le32(e + 8);
    }
    return false;
}

uint32_t DwDrive::image_header(uint32_t size, Geometry* g)
{
    static char const s_nhd[] = "T98HDDIMAGE.R0";
    uint8_t  b[2 * dw::SECTOR_SIZE];
    uint32_t head;
    if (read(0, b) != dw::E_OK || read(1, b + dw::SECTOR_SIZE) != dw::E_OK)
        return 0;
    if (std::memcmp(b, s_nhd, sizeof s_nhd) == 0) {
        head     = le32(b + 272);
        g->heads = le16(b + 280);
        g->spt   = le16(b + 282);
        g->bytes = le16(b + 284);
    } else {
        head     = le32(b + 8);
        g->bytes = le32(b + 16);
        g->spt   = le32(b + 20);
        g->heads = le32(b + 24);
        if (le32(b) != 0 || g->spt > 255 || g->heads > 255
            || (uint64_t)g->bytes * g->spt * g->heads * le32(b + 28) != le32(b + 12))
            return 0;
    }
    if (g->bytes < 256 || g->bytes > 2048 || !pow2(g->bytes) || g->spt == 0 || g->heads == 0 || g->spt > 255 || g->heads > 255)
        return 0;
    if (head == 0 || head % dw::SECTOR_SIZE != 0 || head / dw::SECTOR_SIZE >= size)
        return 0;
    return head / dw::SECTOR_SIZE;
}

bool DwDrive::pc98_volume(uint32_t size, Geometry const& g)
{
    uint8_t  v[dw::SECTOR_SIZE];
    uint8_t  t[PC98_PARTS * PC98_ENTRY];
    uint32_t k = g.bytes / dw::SECTOR_SIZE;
    if (read(0, v) != dw::E_OK || std::memcmp(v + 4, "IPL1", 4) != 0)
        return false;
    if (read(k, t) != dw::E_OK || read(k + 1, t + dw::SECTOR_SIZE) != dw::E_OK)
        return false;
    for (uint8_t const* e = t; e < t + sizeof t; e += PC98_ENTRY) {
        uint32_t c   = le16(e + 10);
        uint32_t end = le16(e + 14);
        if (e[0] == 0 || c == 0 || end < c)
            continue;
        uint32_t n    = g.heads * g.spt;
        uint32_t last = n;
        if (n == 0) {
            if (e[8] != 0 || e[9] != 0)
                continue;
            n    = 1;
            last = MAX_CYL;
        }
        for (; n <= last; ++n) {
            uint64_t s = ((uint64_t)c * n + (uint64_t)e[9] * g.spt + e[8]) * k;
            if (s >= size)
                break;
            if (read((uint32_t)s, v) != dw::E_OK || !fat_boot(v) || le16(v + 24) * le16(v + 26) != n)
                continue;
            if (!take_part())
                break;
            uint64_t z = ((uint64_t)end + 1) * n * k;
            base_ += (uint32_t)s;
            count_ = (uint32_t)((z < size ? z : size) - s);
            return true;
        }
    }
    return false;
}

bool DwDrive::os9_volume(uint32_t lsn, uint32_t size)
{
    uint8_t b[dw::SECTOR_SIZE];
    uint8_t d[dw::SECTOR_SIZE];
    if (size <= lsn || read(lsn, b) != dw::E_OK)
        return false;
    uint32_t tot = be24(b);
    uint32_t map = ((uint32_t)b[4] << 8) | b[5];
    uint32_t bit = ((uint32_t)b[6] << 8) | b[7];
    uint32_t dir = be24(b + 8);
    if (tot == 0 || tot > size - lsn || !pow2(bit) || (uint64_t)map * 8 * bit < tot || dir == 0 || dir >= tot)
        return false;
    return read(lsn + dir, d) == dw::E_OK && (d[0] & 0x80) != 0;
}

bool DwDrive::find_volume()
{
#ifdef _WIN32
    long long len = _fseeki64(fp_, 0, SEEK_END) == 0 ? _ftelli64(fp_) : 0;
#else
    long long len = fseeko(fp_, 0, SEEK_END) == 0 ? (long long)ftello(fp_) : 0;
#endif
    if (len <= 0 || len / dw::SECTOR_SIZE > 0x7FFFFFFF)
        return want_ == 1;
    uint32_t size = (uint32_t)(len / dw::SECTOR_SIZE);
    Geometry g    = { 0, 0, 0 };
    uint32_t head = image_header(size, &g);
    if (head != 0) {
        base_  = head;
        count_ = size - head;
        size   = count_;
    }
    if (os9_volume(0, size))
        return want_ == 1;
    if (head == 0)
        g = { 512, 0, 0 };
    if (pc98_volume(size, g))
        return true;
    if (seen_ == 0 && head == 0 && pc98_volume(size, { 256, 0, 0 }))
        return true;
    if (seen_ == 0 && dos_volume(size))
        return true;
    if (seen_ != 0)
        return false;
    if (os9_volume(FM11_HD_BOOT, size)) {
        base_ += FM11_HD_BOOT;
        count_ = size - FM11_HD_BOOT;
    }
    return want_ == 1;
}

bool DwDrive::seek(uint32_t lsn)
{
    long long off = ((long long)base_ + lsn) * dw::SECTOR_SIZE;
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
    if ((base_ != 0 && lsn >= count_) || !seek(lsn))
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
    if ((base_ != 0 && lsn >= count_) || !seek(lsn))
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
