// serial.h: serial port link (Win32 COM / POSIX tty), 8N1, no flow control
// SPDX-License-Identifier: BSL-1.0
#pragma once

#include "link.h"

class SerialLink : public Link {
public:
    SerialLink();
    ~SerialLink() override;
    bool open(char const* name, int baud);
    char const* error() const { return err_; }
    bool ready(int timeout_ms) override;
    int  read(uint8_t* buf, int len, int timeout_ms) override;
    bool write(uint8_t const* buf, int len) override;
    void drop() override;
    void close() override;

private:
    char err_[96];
#ifdef _WIN32
    void* h_;
    int   to_ms_;
#else
    int   fd_;
#endif
};
