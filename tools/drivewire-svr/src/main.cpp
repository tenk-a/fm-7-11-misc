// main.cpp: drivewire-svr, a DriveWire 4 host for serial ports and tcp (emulators)
// SPDX-License-Identifier: Zlib
#include "dw_server.h"
#include "log.h"
#include "opts.h"
#include "serial.h"
#include "tcp.h"

#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>

static volatile std::sig_atomic_t g_stop = 0;

static void on_signal(int) { g_stop = 1; }

static void usage()
{
    std::fputs(
        "usage: drivewire-svr -s DEVICE [-0 IMG] [-1 IMG] [-2 IMG] [-3 IMG] [options]\n"
        "  -s, --serial-port DEV   serial port: COMn, /dev/ttyXXX\n"
        "  -b, --baud BAUD         serial speed (default 9600), 8N1, no flow control\n"
        "  -0..-3, --disk0..--disk3 IMG\n"
        "                          disk image (256-byte sectors) for drive 0-3\n"
        "  -r, --read-only         open the following images read-only\n"
        "  -n, --partition N       use FAT partition N of the following hard disk images\n"
        "                          (default 1)\n"
        "  -R, --raw               use the following images from the first sector,\n"
        "                          also a hard disk image (no search for its volume)\n"
        "  -t, --timeout MS        time-out between the bytes of a transaction\n"
        "                          (default 500)\n"
        "  -v, --verbose           log transactions to stderr\n"
        "                          (-vv: every sector, -vvv: bytes)\n"
        "  -L, --log               log to drivewire.log\n"
        "  -l, --log-file FILE     log to FILE\n"
        "  -P, --printer FILE      printer output (default drivewire.prt)\n"
        "  -h, --help\n",
        stderr);
}

static constexpr int OPT_BIND   = 0x100;
static constexpr int OPT_NONINT = 0x101;

static OptLong const s_longs[] = {
    { "tcp-port",        true,  'p' },
    { "bind",            true,  OPT_BIND },
    { "serial-port",     true,  's' },
    { "baud",            true,  'b' },
    { "disk0",           true,  '0' },
    { "disk1",           true,  '1' },
    { "disk2",           true,  '2' },
    { "disk3",           true,  '3' },
    { "read-only",       false, 'r' },
    { "partition",       true,  'n' },
    { "raw",             false, 'R' },
    { "timeout",         true,  't' },
    { "verbose",         false, 'v' },
    { "log",             false, 'L' },
    { "log-file",        true,  'l' },
    { "printer",         true,  'P' },
    { "ip",              true,  'i' },
    { "non-interactive", false, OPT_NONINT },
    { "help",            false, 'h' },
    { nullptr,           false, 0 },
};

static bool all_digits(char const* s)
{
    if (*s == '\0')
        return false;
    for (; *s != '\0'; ++s) {
        if (*s < '0' || *s > '9')
            return false;
    }
    return true;
}

static bool parse_port(char const* s, char* addr, size_t addr_sz, int* port)
{
    if (std::strncmp(s, "tcp:", 4) == 0) {
        s += 4;
        char const* c = std::strrchr(s, ':');
        if (c != nullptr) {
            std::snprintf(addr, addr_sz, "%.*s", (int)(c - s), s);
            s = c + 1;
        }
    }
    *port = std::atoi(s);
    return all_digits(s) && *port > 0 && *port < 65536;
}

int main(int argc, char** argv)
{
    char        addr[64] = "127.0.0.1";
    char const* bind     = nullptr;
    char const* vip      = nullptr;
    int         tport    = 0;
    char const* serial   = nullptr;
    int         baud     = 9600;
    int         gap_ms   = 500;
    char const* prt      = "drivewire.prt";
    char const* logpath  = nullptr;
    int         verbose  = 0;
    bool        ro       = false;
    int         part     = 1;
    char const* img[4]   = { nullptr, nullptr, nullptr, nullptr };
    bool        img_ro[4]   = { false, false, false, false };
    int         img_part[4] = { 1, 1, 1, 1 };

    Opts o(argc, argv, s_longs);
    int  c;
    while ((c = o.next("p:s:b:0:1:2:3:rn:Rt:vLl:P:i:h")) != -1) {
        switch (c) {
        case 'p':
            if (!parse_port(o.arg(), addr, sizeof addr, &tport)) {
                std::fprintf(stderr, "drivewire-svr: bad tcp port %s\n", o.arg());
                return 1;
            }
            break;
        case OPT_BIND: bind = o.arg(); break;
        case 's': serial = o.arg(); break;
        case 'b': baud = std::atoi(o.arg()); break;
        case '0':
        case '1':
        case '2':
        case '3':
            img[c - '0']      = o.arg();
            img_ro[c - '0']   = ro;
            img_part[c - '0'] = part;
            break;
        case 'r': ro = true; break;
        case 'n':
            part = std::atoi(o.arg());
            if (!all_digits(o.arg()) || part < 1 || part > DwDrive::PART_MAX) {
                std::fprintf(stderr, "drivewire-svr: bad partition number %s\n", o.arg());
                return 1;
            }
            break;
        case 'R': part = DwDrive::PART_RAW; break;
        case 't': gap_ms = std::atoi(o.arg()); break;
        case 'v': ++verbose; break;
        case 'L': logpath = "drivewire.log"; break;
        case 'l': logpath = o.arg(); break;
        case 'P': prt = o.arg(); break;
        case 'i': vip = o.arg(); break;
        case OPT_NONINT: break;
        case 'h':
            usage();
            return 0;
        case ':':
            std::fprintf(stderr, "drivewire-svr: %s needs a value\n", o.bad());
            return 1;
        case 0:
            std::fprintf(stderr, "drivewire-svr: unexpected argument %s\n", o.arg());
            return 1;
        default:
            std::fprintf(stderr, "drivewire-svr: unknown option %s\n", o.bad());
            usage();
            return 1;
        }
    }
    if (tport != 0 && serial != nullptr) {
        std::fprintf(stderr, "drivewire-svr: -s and -p cannot be used together\n");
        return 1;
    }
    if (tport == 0 && serial == nullptr) {
        std::fprintf(stderr, "drivewire-svr: give the serial port (-s)\n");
        usage();
        return 1;
    }
    if (bind != nullptr)
        std::snprintf(addr, sizeof addr, "%s", bind);
    log_level(verbose);
    if (logpath != nullptr && !log_file(logpath))
        std::fprintf(stderr, "drivewire-svr: cannot open %s\n", logpath);

    SerialLink ser;
    TcpLink    tcp;
    Link*      link = nullptr;
    if (tport != 0) {
        if (!tcp.listen(addr, tport)) {
            std::fprintf(stderr, "drivewire-svr: cannot listen on %s:%d\n", addr, tport);
            return 1;
        }
        std::fprintf(stderr, "drivewire-svr: listening on %s:%d\n", addr, tport);
        link = &tcp;
    } else {
        if (!ser.open(serial, baud)) {
            std::fprintf(stderr, "drivewire-svr: cannot open %s at %d: %s\n", serial, baud, ser.error());
            return 1;
        }
        std::fprintf(stderr, "drivewire-svr: %s %d 8N1\n", serial, baud);
        link = &ser;
    }

    static DwServer s_server(*link);
    s_server.set_gap_ms(gap_ms);
    s_server.set_print_path(prt);
    s_server.set_listen_addr(vip != nullptr ? vip : addr);
    for (int i = 0; i < 4; ++i) {
        if (img[i] == nullptr)
            continue;
        if (!s_server.drive(i).open(img[i], img_ro[i], img_part[i])) {
            if (img_part[i] > 1)
                std::fprintf(stderr, "drivewire-svr: cannot open %s or no partition %d in it\n", img[i], img_part[i]);
            else
                std::fprintf(stderr, "drivewire-svr: cannot open %s\n", img[i]);
            return 1;
        }
        DwDrive const& d = s_server.drive(i);
        std::fprintf(stderr, "drivewire-svr: drive %d %s%s%s\n", i, img[i], d.read_only() ? " (read-only)" : "",
                     d.base() != 0 ? " (hard disk image)" : "");
    }

    std::signal(SIGINT, on_signal);
    std::signal(SIGTERM, on_signal);
#ifndef _WIN32
    std::signal(SIGPIPE, SIG_IGN);
#endif
    s_server.run(&g_stop);
    log_close();
    return 0;
}
