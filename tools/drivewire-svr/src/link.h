// link.h: byte link (serial port or tcp connection) with read timeouts
// SPDX-License-Identifier: BSL-1.0
#pragma once

#include <cstdint>

class Link {
public:
    virtual ~Link() {}
    virtual bool ready(int timeout_ms) = 0;
    virtual int  read(uint8_t* buf, int len, int timeout_ms) = 0;
    virtual bool write(uint8_t const* buf, int len) = 0;
    virtual void drop() = 0;
    virtual void close() = 0;

    int read_full(uint8_t* buf, int len, int gap_ms)
    {
        int n = 0;
        while (n < len) {
            int r = read(buf + n, len - n, gap_ms);
            if (r <= 0)
                return r < 0 ? -1 : n;
            n += r;
        }
        return n;
    }
};
