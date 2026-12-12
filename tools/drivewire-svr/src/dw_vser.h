// dw_vser.h: DriveWire 4 virtual serial channels, each with a virtual modem (AT, dw, tcp)
// SPDX-License-Identifier: Zlib
#pragma once

#include "dw_defs.h"
#include "dw_disk.h"
#include "sock.h"

#include <array>
#include <cstdarg>
#include <cstdint>

class DwVSer {
public:
    static constexpr int CHANNELS  = 15;
    static constexpr int RING      = 4096;
    static constexpr int TXBUF     = 1024;
    static constexpr int LINE      = 256;
    static constexpr int LISTENERS = 8;
    static constexpr int PENDING   = 16;

    explicit DwVSer(std::array<DwDrive, dw::DRIVE_COUNT>& drives);
    ~DwVSer();
    DwVSer(DwVSer const&) = delete;
    DwVSer& operator=(DwVSer const&) = delete;

    void set_listen_addr(char const* addr);
    void open(int ch);
    void close(int ch);
    void reset();
    void put(int ch, uint8_t b);
    void pump();
    void poll(uint8_t* r);
    bool take(int ch, uint8_t* p, int n);
    void flush();
    bool tx_pending() const;

private:
    enum Mode : uint8_t { M_FREE, M_CMD, M_DIAL, M_ONLINE };
    enum Result { R_OK = 0, R_CONNECT = 1, R_RING = 2, R_NOCARRIER = 3, R_ERROR = 4 };

    struct Chan {
        Mode         mode;
        bool         api;
        bool         closing;
        bool         echo;
        bool         verbose;
        bool         quiet;
        bool         telnet;
        uint8_t      tstate;
        uint8_t      tverb;
        sock::Handle s;
        uint16_t     head;
        uint16_t     count;
        uint16_t     txn;
        uint16_t     linen;
        uint16_t     lastn;
        char         peer[64];
        uint8_t      sreg[256];
        uint8_t      ring[RING];
        uint8_t      tx[TXBUF];
        char         line[LINE];
        char         last[LINE];
    };
    struct Listener {
        sock::Handle s;
        int          port;
        int          ch;
        bool         telnet;
    };
    struct Pend {
        sock::Handle s;
        int          id;
        int          port;
        int          ch;
        bool         telnet;
        char         peer[48];
    };

    void chan_start(int ch);
    void chan_free(int ch);
    void hangup(Chan& c);
    void modem_reset(Chan& c);
    void ring_put(Chan& c, uint8_t b);
    void ring_puts(Chan& c, char const* s);
    void vline(Chan& c, bool lf, char const* fmt, va_list ap);
    void out_line(Chan& c, char const* fmt, ...);
    void text_line(Chan& c, char const* fmt, ...);
    void result(Chan& c, Result r);
    void ok(Chan& c);
    void fail(Chan& c, int code, char const* msg);
    void input(int ch, uint8_t b);
    void do_line(int ch, char const* p);
    void at_cmd(int ch, char const* p);
    void dial(int ch, char const* p);
    void api_cmd(int ch, char* p);
    void tcp_cmd(int ch, char** w, int n);
    void dw_cmd(int ch, char** w, int n);
    void lost(int ch);
    void send_tx(Chan& c, int ch);
    void tx_put(Chan& c, int ch, uint8_t b);
    void telnet_in(Chan& c, int ch, uint8_t const* p, int n);
    void telnet_opt(Chan& c, int ch, uint8_t verb, uint8_t opt);

    std::array<DwDrive, dw::DRIVE_COUNT>& drives_;
    std::array<Chan, CHANNELS>            chans_;
    std::array<Listener, LISTENERS>       listens_;
    std::array<Pend, PENDING>             pends_;
    char                                  addr_[64];
    int                                   rr_;
    int                                   next_id_;
};
