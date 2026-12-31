// dw_vser.cpp: DriveWire 4 virtual serial channels, virtual modem, dw and tcp commands
// SPDX-License-Identifier: Zlib
#include "dw_vser.h"
#include "log.h"

#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>

enum : uint8_t {
    T_SE   = 240,
    T_SB   = 250,
    T_WILL = 251,
    T_WONT = 252,
    T_DO   = 253,
    T_DONT = 254,
    T_IAC  = 255,
    T_ECHO = 1,
    T_SGA  = 3,
};
enum : uint8_t { TS_DATA, TS_CR, TS_IAC, TS_OPT, TS_SB, TS_SBIAC };

static char lower(char c) { return (c >= 'A' && c <= 'Z') ? (char)(c - 'A' + 'a') : c; }
static char upper(char c) { return (c >= 'a' && c <= 'z') ? (char)(c - 'a' + 'A') : c; }

static bool same(char const* a, char const* b)
{
    for (; *a != '\0' && *b != '\0'; ++a, ++b) {
        if (lower(*a) != lower(*b))
            return false;
    }
    return *a == *b;
}

static int pick(char const* w, char const* const* list)
{
    if (w == nullptr || *w == '\0')
        return -1;
    size_t n   = std::strlen(w);
    int    hit = -1;
    for (int i = 0; list[i] != nullptr; ++i) {
        size_t j = 0;
        while (j < n && list[i][j] != '\0' && lower(w[j]) == list[i][j])
            ++j;
        if (j < n)
            continue;
        if (list[i][j] == '\0')
            return i;
        if (hit >= 0)
            return -1;
        hit = i;
    }
    return hit;
}

static int num(char const*& p)
{
    int v = 0;
    while (*p >= '0' && *p <= '9')
        v = v * 10 + (*p++ - '0');
    return v;
}

static bool to_int(char const* s, int* v)
{
    if (s == nullptr || *s == '\0')
        return false;
    char* e = nullptr;
    long  l = std::strtol(s, &e, 10);
    if (*e != '\0' || l < 0 || l > 65535)
        return false;
    *v = (int)l;
    return true;
}

DwVSer::DwVSer(std::array<DwDrive, dw::DRIVE_COUNT>& drives)
    : drives_(drives), rr_(CHANNELS - 1), next_id_(1)
{
    std::snprintf(addr_, sizeof addr_, "127.0.0.1");
    for (auto& c : chans_) {
        c.mode  = M_FREE;
        c.s     = sock::BAD;
        c.lastn = 0;
    }
    for (auto& l : listens_)
        l.s = sock::BAD;
    for (auto& p : pends_)
        p.s = sock::BAD;
}

DwVSer::~DwVSer() { reset(); }

void DwVSer::set_listen_addr(char const* addr) { std::snprintf(addr_, sizeof addr_, "%s", addr); }

void DwVSer::modem_reset(Chan& c)
{
    c.echo    = true;
    c.verbose = true;
    c.quiet   = false;
    std::memset(c.sreg, 0, sizeof c.sreg);
    c.sreg[2]  = '+';
    c.sreg[3]  = '\r';
    c.sreg[4]  = '\n';
    c.sreg[5]  = '\b';
    c.sreg[12] = 50;
}

void DwVSer::chan_start(int ch)
{
    Chan& c   = chans_[(size_t)ch];
    c.mode    = M_CMD;
    c.api     = false;
    c.closing = false;
    c.telnet  = false;
    c.tstate  = TS_DATA;
    c.s       = sock::BAD;
    c.head    = 0;
    c.count   = 0;
    c.txn     = 0;
    c.linen   = 0;
    c.peer[0] = '\0';
    modem_reset(c);
}

void DwVSer::hangup(Chan& c)
{
    if (c.s != sock::BAD)
        sock::close(c.s);
    c.s       = sock::BAD;
    c.txn     = 0;
    c.api     = false;
    c.telnet  = false;
    c.peer[0] = '\0';
    if (c.mode != M_FREE)
        c.mode = M_CMD;
}

void DwVSer::chan_free(int ch)
{
    Chan& c = chans_[(size_t)ch];
    hangup(c);
    for (auto& l : listens_) {
        if (l.s != sock::BAD && l.ch == ch) {
            sock::close(l.s);
            l.s = sock::BAD;
        }
    }
    for (auto& p : pends_) {
        if (p.s != sock::BAD && p.ch == ch) {
            sock::close(p.s);
            p.s = sock::BAD;
        }
    }
    c.mode    = M_FREE;
    c.closing = false;
    c.count   = 0;
}

void DwVSer::open(int ch)
{
    if (ch < 0 || ch >= CHANNELS) {
        log_printf(1, "N%d: no such channel", ch);
        return;
    }
    if (chans_[(size_t)ch].mode != M_FREE)
        return;
    chan_start(ch);
    log_printf(1, "N%d: open", ch);
}

void DwVSer::close(int ch)
{
    if (ch < 0 || ch >= CHANNELS || chans_[(size_t)ch].mode == M_FREE)
        return;
    chan_free(ch);
    log_printf(1, "N%d: close", ch);
}

void DwVSer::reset()
{
    for (int i = 0; i < CHANNELS; ++i) {
        if (chans_[(size_t)i].mode != M_FREE)
            chan_free(i);
    }
    for (auto& l : listens_) {
        sock::close(l.s);
        l.s = sock::BAD;
    }
    for (auto& p : pends_) {
        sock::close(p.s);
        p.s = sock::BAD;
    }
}

void DwVSer::ring_put(Chan& c, uint8_t b)
{
    if (c.count >= RING)
        return;
    c.ring[(c.head + c.count) % RING] = b;
    ++c.count;
}

void DwVSer::ring_puts(Chan& c, char const* s)
{
    while (*s != '\0')
        ring_put(c, (uint8_t)*s++);
}

void DwVSer::vline(Chan& c, bool lf, char const* fmt, va_list ap)
{
    char b[LINE];
    std::vsnprintf(b, sizeof b, fmt, ap);
    ring_puts(c, b);
    ring_put(c, '\r');
    if (lf)
        ring_put(c, '\n');
}

void DwVSer::out_line(Chan& c, char const* fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    vline(c, false, fmt, ap);
    va_end(ap);
}

void DwVSer::text_line(Chan& c, char const* fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    vline(c, true, fmt, ap);
    va_end(ap);
}

void DwVSer::result(Chan& c, Result r)
{
    static char const* const s_text[] = { "OK", "CONNECT", "RING", "NO CARRIER", "ERROR" };
    if (c.quiet)
        return;
    if (c.verbose) {
        ring_put(c, c.sreg[3]);
        ring_put(c, c.sreg[4]);
        ring_puts(c, s_text[r]);
        ring_put(c, c.sreg[3]);
        ring_put(c, c.sreg[4]);
    } else {
        ring_put(c, (uint8_t)('0' + r));
        ring_put(c, c.sreg[3]);
    }
}

void DwVSer::ok(Chan& c) { out_line(c, "OK"); }

void DwVSer::fail(Chan& c, int code, char const* msg)
{
    out_line(c, "FAIL %d %s", code, msg);
    c.closing = true;
}

void DwVSer::put(int ch, uint8_t b)
{
    if (ch < 0 || ch >= CHANNELS)
        return;
    Chan& c = chans_[(size_t)ch];
    if (c.mode == M_FREE)
        open(ch);
    if (c.closing)
        return;
    switch (c.mode) {
    case M_CMD:
        input(ch, b);
        break;
    case M_ONLINE:
        if (c.telnet && b == T_IAC)
            tx_put(c, ch, b);
        tx_put(c, ch, b);
        break;
    default:
        break;
    }
}

void DwVSer::tx_put(Chan& c, int ch, uint8_t b)
{
    if (c.txn >= TXBUF)
        send_tx(c, ch);
    if (c.txn < TXBUF)
        c.tx[c.txn++] = b;
    else
        log_printf(1, "N%d: output to %s lost", ch, c.peer);
}

void DwVSer::telnet_opt(Chan& c, int ch, uint8_t verb, uint8_t opt)
{
    uint8_t answer = 0;
    if (verb == T_DO && opt != T_ECHO && opt != T_SGA)
        answer = T_WONT;
    else if (verb == T_WILL)
        answer = opt == T_SGA ? T_DO : T_DONT;
    if (answer == 0)
        return;
    tx_put(c, ch, T_IAC);
    tx_put(c, ch, answer);
    tx_put(c, ch, opt);
}

void DwVSer::telnet_in(Chan& c, int ch, uint8_t const* p, int n)
{
    for (int i = 0; i < n; ++i) {
        uint8_t b = p[i];
        switch (c.tstate) {
        case TS_CR:
            c.tstate = TS_DATA;
            if (b == 0 || b == '\n')
                break;
            if (b == T_IAC) {
                c.tstate = TS_IAC;
                break;
            }
            ring_put(c, b);
            if (b == '\r')
                c.tstate = TS_CR;
            break;
        case TS_DATA:
            if (b == T_IAC) {
                c.tstate = TS_IAC;
                break;
            }
            ring_put(c, b);
            if (b == '\r')
                c.tstate = TS_CR;
            break;
        case TS_IAC:
            c.tstate = TS_DATA;
            if (b == T_IAC) {
                ring_put(c, b);
            } else if (b >= T_WILL) {
                c.tverb  = b;
                c.tstate = TS_OPT;
            } else if (b == T_SB) {
                c.tstate = TS_SB;
            }
            break;
        case TS_OPT:
            c.tstate = TS_DATA;
            telnet_opt(c, ch, c.tverb, b);
            break;
        case TS_SB:
            if (b == T_IAC)
                c.tstate = TS_SBIAC;
            break;
        default:
            c.tstate = b == T_SE ? TS_DATA : TS_SB;
            break;
        }
    }
}

void DwVSer::input(int ch, uint8_t b)
{
    Chan& c  = chans_[(size_t)ch];
    bool  at = c.linen > 0 && lower(c.line[0]) == 'a';
    if (b == c.sreg[3]) {
        if (at && c.echo)
            ring_put(c, b);
        c.line[c.linen] = '\0';
        c.linen         = 0;
        do_line(ch, c.line);
        return;
    }
    if (b == c.sreg[4] || b == 0)
        return;
    if (b == c.sreg[5]) {
        if (c.linen > 0) {
            --c.linen;
            if (at && c.echo)
                ring_put(c, b);
        }
        return;
    }
    if (c.linen == 1 && at && b == '/') {
        if (c.echo) {
            ring_put(c, b);
            ring_put(c, c.sreg[3]);
        }
        c.linen = 0;
        if (c.lastn > 0)
            at_cmd(ch, c.last + 2);
        else
            result(c, R_ERROR);
        return;
    }
    if (c.linen < LINE - 1)
        c.line[c.linen++] = (char)b;
    if (lower(c.line[0]) == 'a' && c.echo)
        ring_put(c, b);
}

void DwVSer::do_line(int ch, char const* p)
{
    Chan& c = chans_[(size_t)ch];
    while (*p == ' ')
        ++p;
    if (*p == '\0')
        return;
    log_printf(1, "N%d: %s", ch, p);
    if (lower(p[0]) == 'a' && lower(p[1]) == 't') {
        std::snprintf(c.last, sizeof c.last, "%s", p);
        c.lastn = (uint16_t)std::strlen(c.last);
        at_cmd(ch, c.last + 2);
        return;
    }
    if (lower(p[0]) == 'a') {
        result(c, R_ERROR);
        return;
    }
    char buf[LINE];
    std::snprintf(buf, sizeof buf, "%s", p);
    api_cmd(ch, buf);
}

void DwVSer::at_cmd(int ch, char const* p)
{
    Chan& c = chans_[(size_t)ch];
    for (;;) {
        while (*p == ' ')
            ++p;
        char k = upper(*p);
        if (k == '\0')
            break;
        ++p;
        switch (k) {
        case 'A':
            result(c, R_NOCARRIER);
            return;
        case 'D':
            dial(ch, p);
            return;
        case 'E':
            c.echo = num(p) != 0;
            break;
        case 'H':
            num(p);
            hangup(c);
            break;
        case 'I':
            num(p);
            ring_puts(c, "drivewire-svr, DriveWire 4 virtual modem");
            ring_put(c, c.sreg[3]);
            ring_put(c, c.sreg[4]);
            break;
        case 'O':
            num(p);
            if (c.s == sock::BAD) {
                result(c, R_NOCARRIER);
                return;
            }
            c.mode = M_ONLINE;
            result(c, R_CONNECT);
            return;
        case 'Q':
            c.quiet = num(p) != 0;
            break;
        case 'V':
            c.verbose = num(p) != 0;
            break;
        case 'Z':
            num(p);
            hangup(c);
            modem_reset(c);
            break;
        case 'S':
            {
                if (*p < '0' || *p > '9') {
                    result(c, R_ERROR);
                    return;
                }
                int r = num(p);
                if (r > 255) {
                    result(c, R_ERROR);
                    return;
                }
                if (*p == '=') {
                    ++p;
                    c.sreg[r] = (uint8_t)num(p);
                } else if (*p == '?') {
                    ++p;
                    char b[8];
                    std::snprintf(b, sizeof b, "%03u", c.sreg[r]);
                    ring_puts(c, b);
                    ring_put(c, c.sreg[3]);
                    ring_put(c, c.sreg[4]);
                }
            }
            break;
        case '&':
            {
                char f = upper(*p);
                if (f < 'A' || f > 'Z') {
                    result(c, R_ERROR);
                    return;
                }
                ++p;
                num(p);
                if (f == 'F') {
                    modem_reset(c);
                } else if (f == 'V') {
                    char b[LINE];
                    std::snprintf(b, sizeof b, "E%d Q%d V%d S0=%u S1=%u S2=%u S3=%u S4=%u S5=%u S12=%u",
                                  c.echo ? 1 : 0, c.quiet ? 1 : 0, c.verbose ? 1 : 0, c.sreg[0], c.sreg[1],
                                  c.sreg[2], c.sreg[3], c.sreg[4], c.sreg[5], c.sreg[12]);
                    ring_puts(c, b);
                    ring_put(c, c.sreg[3]);
                    ring_put(c, c.sreg[4]);
                }
            }
            break;
        case 'B':
        case 'C':
        case 'L':
        case 'M':
        case 'N':
        case 'P':
        case 'T':
        case 'W':
        case 'X':
            num(p);
            break;
        default:
            result(c, R_ERROR);
            return;
        }
    }
    result(c, R_OK);
}

void DwVSer::dial(int ch, char const* p)
{
    Chan& c = chans_[(size_t)ch];
    while (*p == ' ')
        ++p;
    if (upper(*p) == 'T' || upper(*p) == 'P')
        ++p;
    while (*p == ' ')
        ++p;
    char host[64];
    int  n = 0;
    while (*p != '\0' && *p != ':' && *p != ' ' && n < (int)sizeof host - 1)
        host[n++] = *p++;
    host[n]  = '\0';
    int port = 23;
    if (*p == ':' || *p == ' ') {
        ++p;
        port = num(p);
    }
    if (n == 0 || port <= 0 || port > 65535) {
        result(c, R_ERROR);
        return;
    }
    hangup(c);
    c.s = sock::connect_start(host, port);
    std::snprintf(c.peer, sizeof c.peer, "%s:%d", host, port);
    if (c.s == sock::BAD) {
        log_printf(1, "N%d: cannot dial %s", ch, c.peer);
        result(c, R_NOCARRIER);
        return;
    }
    c.mode = M_DIAL;
    c.api  = false;
}

void DwVSer::api_cmd(int ch, char* p)
{
    char* w[8];
    int   n = 0;
    while (n < 8) {
        while (*p == ' ')
            *p++ = '\0';
        if (*p == '\0')
            break;
        w[n++] = p;
        while (*p != '\0' && *p != ' ')
            ++p;
    }
    if (n > 0 && same(w[0], "tcp")) {
        tcp_cmd(ch, w, n);
    } else if (n > 0 && same(w[0], "dw")) {
        dw_cmd(ch, w, n);
    } else {
        fail(chans_[(size_t)ch], 10, "syntax error");
    }
}

void DwVSer::tcp_cmd(int ch, char** w, int n)
{
    static char const* const s_sub[] = { "connect", "listen", "join", "kill", nullptr };
    Chan& c = chans_[(size_t)ch];
    int   k = pick(n > 1 ? w[1] : nullptr, s_sub);
    int   v = 0;
    switch (k) {
    case 0:
        {
            if (n < 3) {
                fail(c, 10, "usage: tcp connect host port");
                return;
            }
            char* host = w[2];
            char* ps   = std::strchr(host, ':');
            if (ps != nullptr)
                *ps++ = '\0';
            else if (n > 3)
                ps = w[3];
            if (!to_int(ps, &v) || v == 0) {
                fail(c, 10, "usage: tcp connect host port");
                return;
            }
            hangup(c);
            c.s = sock::connect_start(host, v);
            std::snprintf(c.peer, sizeof c.peer, "%s:%d", host, v);
            if (c.s == sock::BAD) {
                fail(c, 122, "unknown host");
                return;
            }
            c.mode = M_DIAL;
            c.api  = true;
        }
        break;
    case 1:
        {
            if (!to_int(n > 2 ? w[2] : nullptr, &v) || v == 0) {
                fail(c, 10, "usage: tcp listen port [telnet]");
                return;
            }
            bool telnet = false;
            for (int i = 3; i < n; ++i)
                telnet = telnet || same(w[i], "telnet");
            Listener* l = nullptr;
            for (auto& e : listens_) {
                if (e.s == sock::BAD) {
                    l = &e;
                    break;
                }
            }
            if (l == nullptr) {
                fail(c, 120, "too many listening ports");
                return;
            }
            l->s = sock::listen(addr_, v);
            if (l->s == sock::BAD) {
                fail(c, 120, "cannot listen on the port");
                return;
            }
            l->port   = v;
            l->ch     = ch;
            l->telnet = telnet;
            log_printf(1, "N%d: listening on %s:%d%s", ch, addr_, v, telnet ? " (telnet)" : "");
            ok(c);
        }
        break;
    case 2:
    case 3:
        {
            Pend* q = nullptr;
            if (to_int(n > 2 ? w[2] : nullptr, &v)) {
                for (auto& e : pends_) {
                    if (e.s != sock::BAD && e.id == v) {
                        q = &e;
                        break;
                    }
                }
            }
            if (q == nullptr) {
                fail(c, 123, "no such connection");
                return;
            }
            if (k == 3) {
                sock::close(q->s);
                q->s = sock::BAD;
                ok(c);
                c.closing = true;
                return;
            }
            hangup(c);
            c.s = q->s;
            std::snprintf(c.peer, sizeof c.peer, "%s", q->peer);
            q->s     = sock::BAD;
            c.mode   = M_ONLINE;
            c.api    = true;
            c.telnet = q->telnet;
            c.tstate = TS_DATA;
            log_printf(1, "N%d: joined %d (%s)", ch, v, c.peer);
            ok(c);
        }
        break;
    default:
        fail(c, 10, "tcp connect | listen | join | kill");
        break;
    }
}

void DwVSer::dw_cmd(int ch, char** w, int n)
{
    static char const* const s_top[]  = { "disk", "net", "server", nullptr };
    static char const* const s_disk[] = { "show", "insert", "eject", nullptr };
    static char const* const s_show[] = { "show", nullptr };
    static char const* const s_srv[]  = { "status", nullptr };
    Chan& c = chans_[(size_t)ch];
    int   t = pick(n > 1 ? w[1] : nullptr, s_top);
    int   s = -1;
    if (t == 0)
        s = pick(n > 2 ? w[2] : nullptr, s_disk);
    else if (t == 1)
        s = pick(n > 2 ? w[2] : nullptr, s_show);
    else if (t == 2)
        s = pick(n > 2 ? w[2] : nullptr, s_srv);
    if (s < 0) {
        fail(c, 10, "dw disk show | insert N PATH [raw | PARTITION] | eject N, dw net show, dw server status");
        return;
    }
    int d = 0;
    if (t == 0 && s > 0) {
        if (!to_int(n > 3 ? w[3] : nullptr, &d) || d >= dw::DRIVE_COUNT) {
            fail(c, 101, "invalid drive");
            return;
        }
        if (s == 1) {
            int  part = 1;
            bool good = n == 5;
            if (n > 5) {
                if (std::strcmp(w[5], "raw") == 0) {
                    part = DwDrive::PART_RAW;
                    good = true;
                } else {
                    good = to_int(w[5], &part) && part >= 1 && part <= DwDrive::PART_MAX;
                }
            }
            if (!good) {
                fail(c, 10, "usage: dw disk insert N PATH [raw | PARTITION]");
                return;
            }
            if (!drives_[(size_t)d].open(w[4], false, part)) {
                fail(c, 100, part > 1 ? "cannot open the image or no such partition" : "cannot open the image");
                return;
            }
            log_printf(1, "drive %d %s%s%s", d, w[4], drives_[(size_t)d].read_only() ? " (read-only)" : "",
                       drives_[(size_t)d].base() != 0 ? " (hard disk image)" : "");
        } else {
            drives_[(size_t)d].close();
            log_printf(1, "drive %d ejected", d);
        }
        ok(c);
        c.closing = true;
        return;
    }
    ok(c);
    if (t == 0) {
        for (int i = 0; i < dw::DRIVE_COUNT; ++i) {
            DwDrive const& e = drives_[(size_t)i];
            if (e.loaded())
                text_line(c, "X%-3d %s%s", i, e.path(), e.read_only() ? " (read-only)" : "");
        }
    } else if (t == 1) {
        for (int i = 0; i < CHANNELS; ++i) {
            Chan const& e = chans_[(size_t)i];
            if (e.s != sock::BAD)
                text_line(c, "N%-2d %s %s", i, e.mode == M_DIAL ? "dialing" : "online", e.peer);
        }
        for (auto const& e : listens_) {
            if (e.s != sock::BAD)
                text_line(c, "N%-2d listening %d%s", e.ch, e.port, e.telnet ? " telnet" : "");
        }
        for (auto const& e : pends_) {
            if (e.s != sock::BAD)
                text_line(c, "%d %d %s waiting", e.id, e.port, e.peer);
        }
    } else {
        int open = 0;
        for (auto const& e : chans_)
            open += e.mode != M_FREE ? 1 : 0;
        text_line(c, "drivewire-svr, DriveWire 4");
        text_line(c, "channels open: %d", open);
    }
    c.closing = true;
}

void DwVSer::lost(int ch)
{
    Chan& c = chans_[(size_t)ch];
    log_printf(1, "N%d: %s closed", ch, c.peer);
    bool api = c.api;
    hangup(c);
    if (api)
        c.closing = true;
    else
        result(c, R_NOCARRIER);
}

void DwVSer::send_tx(Chan& c, int ch)
{
    if (c.txn == 0 || c.mode != M_ONLINE || c.s == sock::BAD)
        return;
    int r = sock::send(c.s, c.tx, c.txn);
    if (r < 0) {
        lost(ch);
        return;
    }
    if (r > 0) {
        std::memmove(c.tx, c.tx + r, (size_t)(c.txn - r));
        c.txn = (uint16_t)(c.txn - r);
    }
}

void DwVSer::flush()
{
    for (int i = 0; i < CHANNELS; ++i)
        send_tx(chans_[(size_t)i], i);
}

bool DwVSer::tx_pending() const
{
    for (auto const& c : chans_) {
        if (c.txn > 0 && c.mode == M_ONLINE)
            return true;
    }
    return false;
}

void DwVSer::pump()
{
    flush();
    for (auto& l : listens_) {
        if (l.s == sock::BAD)
            continue;
        for (;;) {
            char         peer[48];
            sock::Handle s = sock::accept(l.s, peer, sizeof peer);
            if (s == sock::BAD)
                break;
            Pend* q = nullptr;
            for (auto& e : pends_) {
                if (e.s == sock::BAD) {
                    q = &e;
                    break;
                }
            }
            if (q == nullptr) {
                log_printf(1, "N%d: %s on %d refused (too many waiting)", l.ch, peer, l.port);
                sock::close(s);
                continue;
            }
            q->s      = s;
            q->id     = next_id_;
            q->port   = l.port;
            q->ch     = l.ch;
            q->telnet = l.telnet;
            std::snprintf(q->peer, sizeof q->peer, "%s", peer);
            if (l.telnet) {
                static uint8_t const s_hello[] = { T_IAC, T_WILL, T_ECHO, T_IAC, T_WILL, T_SGA };
                sock::send(s, s_hello, (int)sizeof s_hello);
            }
            next_id_ = next_id_ >= 9999 ? 1 : next_id_ + 1;
            log_printf(1, "N%d: connection %d from %s on %d", l.ch, q->id, peer, l.port);
            out_line(chans_[(size_t)l.ch], "%d %d %s", q->id, q->port, q->peer);
        }
    }
    for (int i = 0; i < CHANNELS; ++i) {
        Chan& c = chans_[(size_t)i];
        if (c.mode == M_DIAL) {
            int r = sock::connect_check(c.s);
            if (r > 0) {
                c.mode = M_ONLINE;
                log_printf(1, "N%d: connected to %s", i, c.peer);
                if (c.api)
                    ok(c);
                else
                    result(c, R_CONNECT);
                send_tx(c, i);
            } else if (r < 0) {
                log_printf(1, "N%d: cannot connect to %s", i, c.peer);
                bool api = c.api;
                hangup(c);
                if (api)
                    fail(c, 121, "cannot connect");
                else
                    result(c, R_NOCARRIER);
            }
        }
        while (c.mode == M_ONLINE && c.telnet && c.count < RING) {
            uint8_t b[RING];
            int     r = sock::recv(c.s, b, RING - c.count);
            if (r == 0)
                break;
            if (r < 0) {
                lost(i);
                break;
            }
            telnet_in(c, i, b, r);
        }
        while (c.mode == M_ONLINE && !c.telnet && c.count < RING) {
            int tail = (c.head + c.count) % RING;
            int room = RING - c.count;
            if (room > RING - tail)
                room = RING - tail;
            int r = sock::recv(c.s, c.ring + tail, room);
            if (r == 0)
                break;
            if (r < 0) {
                lost(i);
                break;
            }
            c.count = (uint16_t)(c.count + r);
        }
    }
}

void DwVSer::poll(uint8_t* r)
{
    for (int i = 1; i <= CHANNELS; ++i) {
        int   ch = (rr_ + i) % CHANNELS;
        Chan& c  = chans_[(size_t)ch];
        if (c.count == 0)
            continue;
        rr_ = ch;
        if (c.count == 1) {
            r[0]   = (uint8_t)(ch + 1);
            r[1]   = c.ring[c.head];
            c.head = (uint16_t)((c.head + 1) % RING);
            c.count = 0;
        } else {
            r[0] = (uint8_t)(17 + ch);
            r[1] = (uint8_t)(c.count > 255 ? 255 : c.count);
        }
        return;
    }
    for (int ch = 0; ch < CHANNELS; ++ch) {
        Chan& c = chans_[(size_t)ch];
        if (c.closing && c.count == 0) {
            chan_free(ch);
            log_printf(1, "N%d: closed", ch);
            r[0] = 16;
            r[1] = (uint8_t)ch;
            return;
        }
    }
    r[0] = 0;
    r[1] = 0;
}

bool DwVSer::take(int ch, uint8_t* p, int n)
{
    if (ch < 0 || ch >= CHANNELS)
        return false;
    Chan& c = chans_[(size_t)ch];
    if (c.count < n)
        return false;
    for (int i = 0; i < n; ++i) {
        p[i]   = c.ring[c.head];
        c.head = (uint16_t)((c.head + 1) % RING);
    }
    c.count = (uint16_t)(c.count - n);
    return true;
}
