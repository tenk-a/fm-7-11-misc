// tcp.h: tcp link, listening (one peer at a time, accepted again after a drop) or connected
// SPDX-License-Identifier: BSL-1.0
#pragma once

#include "link.h"

#include <cstdint>

class TcpLink : public Link {
public:
    TcpLink();
    ~TcpLink() override;
    bool listen(char const* addr, int port);
    bool connect(char const* host, int port, int timeout_ms);
    bool connected() const { return cs_ != bad_sock; }
    bool ready(int timeout_ms) override;
    int  read(uint8_t* buf, int len, int timeout_ms) override;
    bool write(uint8_t const* buf, int len) override;
    void drop() override;
    void close() override;

    static bool startup();

private:
    static constexpr intptr_t bad_sock = -1;
    intptr_t ls_;
    intptr_t cs_;
};
