// dw_defs.h: DriveWire op codes and error codes
// SPDX-License-Identifier: Zlib
#pragma once

#include <cstdint>

namespace dw {

enum Op : uint8_t {
    OP_NOP           = 0x00,
    OP_NAMEOBJ_MOUNT = 0x01,
    OP_NAMEOBJ_CREATE = 0x02,
    OP_TIME          = 0x23,
    OP_SERREAD       = 0x43,
    OP_SERGETSTAT    = 0x44,
    OP_SERINIT       = 0x45,
    OP_PRINTFLUSH    = 0x46,
    OP_GETSTAT       = 0x47,
    OP_INIT          = 0x49,
    OP_PRINT         = 0x50,
    OP_READ          = 0x52,
    OP_SETSTAT       = 0x53,
    OP_TERM          = 0x54,
    OP_WRITE         = 0x57,
    OP_DWINIT        = 0x5A,
    OP_SERREADM      = 0x63,
    OP_SERWRITEM     = 0x64,
    OP_REREAD        = 0x72,
    OP_REWRITE       = 0x77,
    OP_FASTWRITE     = 0x80,
    OP_SERWRITE      = 0xC3,
    OP_SERSETSTAT    = 0xC4,
    OP_SERTERM       = 0xC5,
    OP_READEX        = 0xD2,
    OP_230K230K      = 0xE6,
    OP_REREADEX      = 0xF2,
    OP_RESET3        = 0xF8,
    OP_230K115K      = 0xFD,
    OP_RESET2        = 0xFE,
    OP_RESET1        = 0xFF,
};

enum Err : uint8_t {
    E_OK     = 0x00,
    E_WP     = 0xF2,
    E_CRC    = 0xF3,
    E_READ   = 0xF4,
    E_WRITE  = 0xF5,
    E_NOTRDY = 0xF6,
};

constexpr int SECTOR_SIZE = 256;
constexpr int DRIVE_COUNT = 256;

inline uint16_t checksum(uint8_t const* p, int n)
{
    uint16_t s = 0;
    for (int i = 0; i < n; ++i)
        s = (uint16_t)(s + p[i]);
    return s;
}

}
