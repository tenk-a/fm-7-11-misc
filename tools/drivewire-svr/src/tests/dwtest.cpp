// dwtest.cpp: starts drivewire-svr on tcp and plays the guest (DriveWire 3 and 4 transactions)
// SPDX-License-Identifier: Zlib
#include "../dw_defs.h"
#include "../tcp.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <initializer_list>

#ifdef _WIN32
#include <windows.h>
#else
#include <csignal>
#include <spawn.h>
#include <sys/wait.h>
#include <unistd.h>
extern char** environ;
#endif

using namespace dw;

static constexpr int IMG0_SECTORS = 128;
static constexpr int IMG1_SECTORS = 16;

static constexpr int CHANNELS = 15;
static constexpr int INBUF    = 4096;

static TcpLink s_link;
static TcpLink s_echo;
static int     s_fail = 0;
static int     s_pass = 0;
static char    s_in[CHANNELS][INBUF];
static int     s_inn[CHANNELS];
static bool    s_closed[CHANNELS];

static uint8_t pat(uint32_t lsn, int i) { return (uint8_t)(lsn * 31u + (uint32_t)i * 7u + (lsn >> 8)); }

static void sleep_ms(int ms)
{
#ifdef _WIN32
    Sleep((DWORD)ms);
#else
    usleep((useconds_t)ms * 1000);
#endif
}

static bool make_image(char const* path, int sectors)
{
    FILE* fp = std::fopen(path, "wb");
    if (fp == nullptr)
        return false;
    uint8_t b[SECTOR_SIZE];
    for (int l = 0; l < sectors; ++l) {
        for (int i = 0; i < SECTOR_SIZE; ++i)
            b[i] = pat((uint32_t)l, i);
        std::fwrite(b, 1, SECTOR_SIZE, fp);
    }
    return std::fclose(fp) == 0;
}

static bool file_sector(char const* path, uint32_t lsn, uint8_t* b)
{
    FILE* fp = std::fopen(path, "rb");
    if (fp == nullptr)
        return false;
    bool ok = std::fseek(fp, (long)lsn * SECTOR_SIZE, SEEK_SET) == 0 && std::fread(b, 1, SECTOR_SIZE, fp) == (size_t)SECTOR_SIZE;
    std::fclose(fp);
    return ok;
}

static void check(bool ok, char const* name)
{
    std::printf("%s %s\n", ok ? "ok  " : "FAIL", name);
    if (ok)
        ++s_pass;
    else
        ++s_fail;
}

static void put(std::initializer_list<uint8_t> b)
{
    s_link.write(b.begin(), (int)b.size());
}

static void put_buf(uint8_t const* p, int n)
{
    s_link.write(p, n);
}

static int get(uint8_t* p, int n, int gap_ms = 2000)
{
    return s_link.read_full(p, n, gap_ms);
}

static bool quiet(int ms)
{
    uint8_t b;
    return s_link.read(&b, 1, ms) == 0;
}

static void req(uint8_t op, uint8_t drv, uint32_t lsn)
{
    put({ op, drv, (uint8_t)(lsn >> 16), (uint8_t)(lsn >> 8), (uint8_t)lsn });
}

static bool sector_is(uint8_t const* b, uint32_t lsn)
{
    for (int i = 0; i < SECTOR_SIZE; ++i) {
        if (b[i] != pat(lsn, i))
            return false;
    }
    return true;
}

static bool all_zero(uint8_t const* b)
{
    for (int i = 0; i < SECTOR_SIZE; ++i) {
        if (b[i] != 0)
            return false;
    }
    return true;
}

static uint8_t readex(uint8_t op, uint8_t drv, uint32_t lsn, uint8_t* b, int sum_delta = 0)
{
    req(op, drv, lsn);
    if (get(b, SECTOR_SIZE) != SECTOR_SIZE)
        return 0xEE;
    uint16_t s = (uint16_t)(checksum(b, SECTOR_SIZE) + sum_delta);
    put({ (uint8_t)(s >> 8), (uint8_t)s });
    uint8_t e = 0xEE;
    if (get(&e, 1) != 1)
        return 0xEE;
    return e;
}

static uint8_t write_sector(uint8_t op, uint8_t drv, uint32_t lsn, uint8_t const* b, int sum_delta = 0)
{
    uint8_t p[5 + SECTOR_SIZE + 2];
    p[0] = op;
    p[1] = drv;
    p[2] = (uint8_t)(lsn >> 16);
    p[3] = (uint8_t)(lsn >> 8);
    p[4] = (uint8_t)lsn;
    std::memcpy(p + 5, b, SECTOR_SIZE);
    uint16_t s = (uint16_t)(checksum(b, SECTOR_SIZE) + sum_delta);
    p[5 + SECTOR_SIZE]     = (uint8_t)(s >> 8);
    p[5 + SECTOR_SIZE + 1] = (uint8_t)s;
    put_buf(p, (int)sizeof p);
    uint8_t e = 0xEE;
    if (get(&e, 1) != 1)
        return 0xEE;
    return e;
}

static bool time_ok()
{
    uint8_t b[6];
    put({ OP_TIME });
    if (get(b, 6) != 6)
        return false;
    std::time_t t  = std::time(nullptr);
    std::tm     tm = *std::localtime(&t);
    return b[0] == (uint8_t)tm.tm_year && b[1] >= 1 && b[1] <= 12 && b[2] >= 1 && b[2] <= 31
        && b[3] < 24 && b[4] < 60 && b[5] < 61;
}

static void echo_service()
{
    uint8_t b[256];
    if (!s_echo.ready(0))
        return;
    int n = s_echo.read(b, (int)sizeof b, 0);
    if (n > 0)
        s_echo.write(b, n);
    else if (n < 0)
        s_echo.drop();
}

static void in_add(int ch, uint8_t c)
{
    if (ch < 0 || ch >= CHANNELS || s_inn[ch] >= INBUF - 1)
        return;
    s_in[ch][s_inn[ch]++] = (char)c;
    s_in[ch][s_inn[ch]]   = '\0';
}

static void in_clear(int ch)
{
    s_inn[ch]    = 0;
    s_in[ch][0]  = '\0';
    s_closed[ch] = false;
}

static bool poll_once()
{
    uint8_t r[2];
    put({ OP_SERREAD });
    if (get(r, 2) != 2)
        return false;
    if (r[0] == 0)
        return false;
    if (r[0] <= 15) {
        in_add(r[0] - 1, r[1]);
    } else if (r[0] == 16) {
        if (r[1] < CHANNELS)
            s_closed[r[1]] = true;
    } else if (r[0] <= 31) {
        uint8_t b[256];
        put({ OP_SERREADM, (uint8_t)(r[0] - 17), r[1] });
        if (get(b, r[1]) != r[1])
            return false;
        for (int i = 0; i < r[1]; ++i)
            in_add(r[0] - 17, b[i]);
    }
    return true;
}

static bool wait_for(int ch, char const* text, int ms = 3000)
{
    for (int t = 0; t < ms; t += 10) {
        echo_service();
        if (std::strstr(s_in[ch], text) != nullptr)
            return true;
        if (!poll_once())
            sleep_ms(10);
    }
    return std::strstr(s_in[ch], text) != nullptr;
}

static bool wait_closed(int ch, int ms = 3000)
{
    for (int t = 0; t < ms && !s_closed[ch]; t += 10) {
        echo_service();
        if (!poll_once())
            sleep_ms(10);
    }
    return s_closed[ch];
}

static void ser_write(int ch, char const* s)
{
    for (; *s != '\0'; ++s)
        put({ (uint8_t)(OP_FASTWRITE + ch), (uint8_t)*s });
}

static int client_read(TcpLink& cl, uint8_t* b, int n)
{
    int got = 0;
    for (int t = 0; t < 2000 && got < n; t += 10) {
        int r = cl.read(b + got, n - got, 10);
        if (r < 0)
            break;
        got += r;
        poll_once();
    }
    return got;
}

static void telnet_tests(int tport)
{
    char    cmd[64];
    uint8_t b[64];
    put({ OP_SERINIT, 7 });
    std::snprintf(cmd, sizeof cmd, "tcp listen %d telnet protect banner\r", tport);
    ser_write(7, cmd);
    check(wait_for(7, "OK\r"), "tcp listen telnet (inetd options): OK");
    in_clear(7);
    TcpLink cl;
    bool    con = cl.connect("127.0.0.1", tport, 2000);
    static uint8_t const s_hello[] = { 255, 251, 1, 255, 251, 3 };
    check(con && client_read(cl, b, 6) == 6 && std::memcmp(b, s_hello, 6) == 0, "telnet: WILL ECHO, WILL SGA to the client");
    std::snprintf(cmd, sizeof cmd, " %d 127.0.0.1\r", tport);
    check(wait_for(7, cmd), "telnet: connection announced");
    int id = std::atoi(s_in[7]);
    put({ OP_SERINIT, 8 });
    std::snprintf(cmd, sizeof cmd, "tcp join %d\r", id);
    ser_write(8, cmd);
    check(wait_for(8, "OK\r"), "telnet: tcp join OK");
    in_clear(8);
    static uint8_t const s_from[] = { 'a', 'b', 255, 255, 255, 253, 1, 255, 251, 24, 255, 250, 24, 1, 255, 240,
                                      '\r', 0, 'c', '\r', '\n', 'd' };
    cl.write(s_from, (int)sizeof s_from);
    char const want[] = "ab\xff\rc\rd";
    check(wait_for(8, "d") && std::strcmp(s_in[8], want) == 0, "telnet: IAC removed, CR NUL / CR LF -> CR");
    static uint8_t const s_dont[] = { 255, 254, 24 };
    check(client_read(cl, b, 3) == 3 && std::memcmp(b, s_dont, 3) == 0, "telnet: WILL TTYPE -> DONT, DO ECHO accepted");
    ser_write(8, "x\xffy");
    static uint8_t const s_to[] = { 'x', 255, 255, 'y' };
    check(client_read(cl, b, 4) == 4 && std::memcmp(b, s_to, 4) == 0, "telnet: guest 255 -> IAC IAC");
    put({ OP_SERTERM, 8 });
    put({ OP_SERTERM, 7 });
    poll_once();
    cl.close();
    in_clear(7);
    in_clear(8);
}

static void part(uint8_t* table, int i, int type, int start, int count)
{
    uint8_t* e = table + 446 + 16 * i;
    if (i == 0)
        std::memset(table + 446, 0, 64);
    e[4]       = (uint8_t)type;
    e[8]       = (uint8_t)start;
    e[9]       = e[10] = e[11] = 0;
    e[12]      = (uint8_t)count;
    e[13]      = e[14] = e[15] = 0;
    table[510] = 0x55;
    table[511] = 0xAA;
}

static void hd_tests()
{
    enum { VOL = 64, DOS_BASE = 64, OS9_BASE = 32 };
    static uint8_t s_img[(DOS_BASE + VOL) * SECTOR_SIZE];
    uint8_t        b[3 + SECTOR_SIZE];
    uint8_t        w[SECTOR_SIZE];
    uint8_t        f[SECTOR_SIZE];
    std::memset(w, 0x5A, sizeof w);
    for (int k = 0; k < 7; ++k) {
        static char const* const s_name[] = { "a DOS partition", "an FM-11 OS-9 hard disk", "a DOS volume without partitions",
                                              "a FAT32 partition", "a logical drive in an extended partition",
                                              "a PC-98 hard disk (NHD)", "a PC-98 hard disk without a header" };
        uint32_t base = k == 1 ? OS9_BASE : k == 2 ? 0 : DOS_BASE;
        std::memset(s_img, 0xE5, sizeof s_img);
        uint8_t* v = s_img + base * SECTOR_SIZE;
        if (k == 1) {
            static uint8_t const s_lsn0[] = { 0, 0, VOL, 0, 0, 8, 0, 1, 0, 0, 2 };
            std::memcpy(v, s_lsn0, sizeof s_lsn0);
            v[2 * SECTOR_SIZE] = 0xBF;
        } else {
            static uint8_t const s_part[] = { 0x80, 1, 1, 0, 1, 3, 32, 0, DOS_BASE / 2, 0, 0, 0, VOL / 2, 0, 0, 0 };
            static uint8_t const s_bpb[]  = { 0xEB, 0x3C, 0x90, 'T', 'E', 'S', 'T', ' ', ' ', ' ', ' ', 0, 2, 1, 1, 0, 2 };
            std::memcpy(s_img + 446, s_part, sizeof s_part);
            s_img[510] = 0x55;
            s_img[511] = 0xAA;
            if (k == 3)
                s_img[446 + 4] = 0x0C;
            if (k == 4) {
                part(s_img, 0, 0x05, 8, DOS_BASE / 2 + VOL / 2 - 8);
                part(s_img + 8 * 512, 0, 0x83, 1, 4);
                part(s_img + 8 * 512, 1, 0x05, 8, VOL / 2 + 16);
                part(s_img + 16 * 512, 0, 0x06, DOS_BASE / 2 - 16, VOL / 2);
            }
            std::memcpy(v, s_bpb, sizeof s_bpb);
            if (k >= 5) {
                static uint8_t const s_geo[] = { 0, 2, 0, 0, 3, 0, 0, 0, 1, 0, 31, 0, 0, 2 };
                uint8_t* d = s_img + (k == 5 ? 512 : 0);
                std::memset(s_img + 446, 0, 64);
                if (k == 5) {
                    std::memcpy(s_img, "T98HDDIMAGE.R0", 15);
                    std::memcpy(s_img + 272, s_geo, sizeof s_geo);
                }
                std::memcpy(d + 4, "IPL1", 4);
                std::memset(d + 512, 0, 512);
                d[512]      = 0xA1;
                d[513]      = 0xA1;
                d[512 + 10] = (uint8_t)(k == 5 ? 1 : 4);
                d[512 + 14] = (uint8_t)(k == 5 ? 2 : 7);
                v[24]       = (uint8_t)(k == 5 ? 31 : 4);
                v[26]       = (uint8_t)(k == 5 ? 1 : 2);
                v[25] = v[27] = 0;
            }
        }
        FILE* fp = std::fopen("dwt2.img", "wb");
        bool  ok = fp != nullptr && std::fwrite(s_img, 1, sizeof s_img, fp) == sizeof s_img;
        if (fp != nullptr)
            std::fclose(fp);
        put({ OP_SERSETSTAT, 5, 0x29 });
        ser_write(5, "dw disk insert 2 dwt2.img\r");
        ok = ok && wait_closed(5) && readex(OP_READEX, 2, 0, b) == E_OK && std::memcmp(b, v, SECTOR_SIZE) == 0;
        ok = ok && write_sector(OP_WRITE, 2, 5, w) == E_OK && file_sector("dwt2.img", base + 5, f) && std::memcmp(f, w, SECTOR_SIZE) == 0;
        if (base != 0) {
            uint32_t n = k != 1 ? (uint32_t)VOL : (uint32_t)(sizeof s_img / SECTOR_SIZE) - base;
            ok = ok && readex(OP_READEX, 2, n - 1, b) == E_OK && readex(OP_READEX, 2, n, b) == E_READ && write_sector(OP_WRITE, 2, n, w) == E_WRITE;
        }
        in_clear(5);
        char what[96];
        std::snprintf(what, sizeof what, "image: %s", s_name[k]);
        check(ok, what);
        put({ OP_SERSETSTAT, 5, 0x29 });
        ser_write(5, "dw disk insert 2 dwt2.img raw\r");
        ok = wait_closed(5) && readex(OP_READEX, 2, 0, b) == E_OK && std::memcmp(b, s_img, SECTOR_SIZE) == 0;
        ok = ok && readex(OP_READEX, 2, DOS_BASE + VOL - 1, b) == E_OK;
        in_clear(5);
        std::snprintf(what, sizeof what, "image, raw: %s", s_name[k]);
        check(ok, what);
    }
}

static void part_tests()
{
    enum { P1 = 8, P2 = 32, SECTORS = 64 };
    static uint8_t const s_bpb[] = { 0xEB, 0x3C, 0x90, 'T', 'E', 'S', 'T', ' ', ' ', ' ', ' ', 0, 2, 1, 1, 0, 2 };
    static uint8_t s_img[SECTORS * 512];
    uint8_t        b[3 + SECTOR_SIZE];
    for (int k = 0; k < 2; ++k) {
        std::memset(s_img, 0, sizeof s_img);
        for (int i = 0; i < 2; ++i) {
            uint8_t* v = s_img + (i == 0 ? P1 : P2) * 512;
            std::memcpy(v, s_bpb, sizeof s_bpb);
            v[24]  = 4;
            v[26]  = 2;
            v[255] = (uint8_t)(i + 1);
        }
        if (k == 0) {
            part(s_img, 0, 0x06, P1, 8);
            part(s_img, 1, 0x05, 24, 40);
            part(s_img + 24 * 512, 0, 0x06, P2 - 24, 32);
        } else {
            std::memcpy(s_img + 4, "IPL1", 4);
            s_img[512] = s_img[512 + 32] = 0xA1;
            s_img[512 + 10] = s_img[512 + 14] = 1;
            s_img[512 + 32 + 10] = 4;
            s_img[512 + 32 + 14] = 7;
        }
        FILE* fp = std::fopen("dwt2.img", "wb");
        bool  ok = fp != nullptr && std::fwrite(s_img, 1, sizeof s_img, fp) == sizeof s_img;
        if (fp != nullptr)
            std::fclose(fp);
        for (int i = 1; i <= 3; ++i) {
            char cmd[64];
            std::snprintf(cmd, sizeof cmd, "dw disk insert 2 dwt2.img %d\r", i);
            put({ OP_SERSETSTAT, 5, 0x29 });
            ser_write(5, cmd);
            ok = ok && wait_closed(5);
            uint8_t r = readex(OP_READEX, 2, 0, b);
            ok = ok && (i < 3 ? r == E_OK && b[255] == i : r == E_NOTRDY);
            in_clear(5);
        }
        check(ok, k == 0 ? "partition 1, 2, none: MBR" : "partition 1, 2, none: PC-98");
    }
}

static void vserial_tests(int port)
{
    char    cmd[64];
    uint8_t b[64];
    int     eport = port + 1;
    int     lport = port + 2;
    if (!s_echo.listen("127.0.0.1", eport)) {
        check(false, "vserial: echo server");
        return;
    }

    put({ OP_DWINIT, 0x01 });
    check(get(b, 1) == 1 && b[0] == 4, "DWINIT: 4 (DriveWire 4)");
    put({ OP_SERREAD });
    check(get(b, 2) == 2 && b[0] == 0 && b[1] == 0, "SERREAD: nothing waiting -> 0 0");

    put({ OP_SERINIT, 1 });
    ser_write(1, "ATZ\r");
    check(wait_for(1, "\r\nOK\r\n") && std::strcmp(s_in[1], "ATZ\r\r\nOK\r\n") == 0, "modem: ATZ echoed, OK");
    in_clear(1);
    ser_write(1, "ATE0 S3?\r");
    check(wait_for(1, "OK\r\n") && std::strstr(s_in[1], "013\r\n") != nullptr, "modem: ATE0, ATS3? -> 013");
    in_clear(1);
    ser_write(1, "A/");
    check(wait_for(1, "OK\r\n") && std::strcmp(s_in[1], "013\r\n\r\nOK\r\n") == 0, "modem: A/ repeats, no echo after E0");
    in_clear(1);
    ser_write(1, "ATV0 X4 &C1\r");
    check(wait_for(1, "0\r") && std::strcmp(s_in[1], "0\r") == 0, "modem: ATV0 -> numeric result, X &C ignored");
    in_clear(1);
    ser_write(1, "ATV1 Y\r");
    check(wait_for(1, "ERROR\r\n"), "modem: unknown command -> ERROR");
    in_clear(1);

    std::snprintf(cmd, sizeof cmd, "ATDT127.0.0.1:%d\r", eport);
    ser_write(1, cmd);
    check(wait_for(1, "\r\nCONNECT\r\n"), "modem: ATDT host:port -> CONNECT");
    ser_write(1, "hello, world");
    check(wait_for(1, "hello, world"), "modem: online, data echoed by the peer");
    s_echo.drop();
    check(wait_for(1, "\r\nNO CARRIER\r\n"), "modem: peer closes -> NO CARRIER");
    in_clear(1);
    ser_write(1, "ATI\r");
    check(wait_for(1, "OK\r\n") && std::strstr(s_in[1], "drivewire-svr") != nullptr, "modem: back in command mode (ATI)");
    in_clear(1);

    put({ OP_SERINIT, 2 });
    std::snprintf(cmd, sizeof cmd, "tcp connect 127.0.0.1:%d 23\r", eport);
    ser_write(2, cmd);
    ser_write(2, "\xff\xffjunk");
    check(wait_for(2, "OK\r") && std::strcmp(s_in[2], "OK\r") == 0, "tcp connect host:port 23: OK (host:port wins), no echo");
    in_clear(2);
    ser_write(2, "abc");
    check(wait_for(2, "abc") && !wait_for(2, "k", 300) && std::strcmp(s_in[2], "abc") == 0,
          "tcp connect: data echoed by the peer, bytes before OK dropped");
    s_echo.drop();
    check(wait_closed(2), "tcp connect: peer closes -> channel closed (status 16)");
    in_clear(2);

    put({ OP_SERINIT, 3 });
    std::snprintf(cmd, sizeof cmd, "tcp listen %d\r", lport);
    ser_write(3, cmd);
    check(wait_for(3, "OK\r"), "tcp listen: OK");
    in_clear(3);
    TcpLink cl;
    bool    con = cl.connect("127.0.0.1", lport, 2000);
    std::snprintf(cmd, sizeof cmd, " %d 127.0.0.1\r", lport);
    check(con && wait_for(3, cmd) && s_in[3][0] >= '1' && s_in[3][0] <= '9', "tcp listen: connection announced (id port host)");
    int id = std::atoi(s_in[3]);
    in_clear(3);
    put({ OP_SERINIT, 4 });
    std::snprintf(cmd, sizeof cmd, "tcp join %d\r", id);
    ser_write(4, cmd);
    check(wait_for(4, "OK\r"), "tcp join: OK");
    in_clear(4);
    cl.write((uint8_t const*)"ping", 4);
    check(wait_for(4, "ping"), "tcp join: peer -> guest");
    ser_write(4, "pong");
    int got = 0;
    for (int t = 0; t < 2000 && got < 4; t += 10) {
        int n = cl.read(b + got, 4 - got, 10);
        if (n < 0)
            break;
        got += n;
        poll_once();
    }
    check(got == 4 && std::memcmp(b, "pong", 4) == 0, "tcp join: guest -> peer");
    put({ OP_SERTERM, 4 });
    poll_once();
    bool eof = false;
    for (int t = 0; t < 2000 && !eof; t += 10)
        eof = cl.read(b, 1, 10) < 0;
    check(eof, "SERTERM: the peer sees the end");
    cl.close();

    telnet_tests(lport + 1);

    put({ OP_SERSETSTAT, 5, 0x29 });
    ser_write(5, "dw disk show\r");
    check(wait_closed(5) && std::strncmp(s_in[5], "OK\rX", 4) == 0 && std::strstr(s_in[5], "X0   dwt0.img\r\n") != nullptr
        && std::strstr(s_in[5], "X1   dwt1.img (read-only)\r\n") != nullptr, "dw disk show: OK CR, the drives CR LF, closed");
    in_clear(5);
    ser_write(5, "dw di ej 1\r");
    check(wait_closed(5) && std::strcmp(s_in[5], "OK\r") == 0, "dw di ej 1 (abbreviated): OK, closed");
    in_clear(5);
    req(OP_READ, 1, 0);
    check(get(b, 1) == 1 && b[0] == E_NOTRDY, "dw disk eject: the drive is empty");
    std::snprintf(cmd, sizeof cmd, "dw disk insert 1 dwt1.img\r");
    ser_write(5, cmd);
    check(wait_closed(5) && std::strcmp(s_in[5], "OK\r") == 0 && readex(OP_READEX, 1, 2, b) == E_OK, "dw disk insert: OK, readable");
    in_clear(5);
    ser_write(5, "dw nonsense\r");
    check(wait_closed(5) && std::strncmp(s_in[5], "FAIL 10 ", 8) == 0, "dw: unknown -> FAIL 10, closed");
    in_clear(5);
    ser_write(5, "tcp connect no.such.host.invalid 23\r");
    check(wait_closed(5, 8000) && std::strncmp(s_in[5], "FAIL 12", 7) == 0, "tcp connect: unknown host -> FAIL, closed");
    in_clear(5);
    hd_tests();
    part_tests();

    put({ OP_SERREADM, 6, 5 });
    check(quiet(400) && time_ok(), "SERREADM: more than waiting -> no reply, then in step");
    uint8_t cs[3 + 26] = { OP_SERSETSTAT, 6, 0x28 };
    put_buf(cs, (int)sizeof cs);
    put({ OP_SERGETSTAT, 6, 0x01, OP_SERWRITE, 6, 'x', OP_SERTERM, 6 });
    check(quiet(300) && time_ok(), "SERSETSTAT SS.ComSt (26 bytes), SERGETSTAT, SERWRITE, SERTERM: no reply");

    put({ OP_RESET1 });
    put({ OP_SERREAD });
    check(get(b, 2) == 2 && b[0] == 0, "RESET: channels closed");
    s_echo.close();
}

static bool connect_server(int port)
{
    for (int i = 0; i < 50; ++i) {
        if (s_link.connect("127.0.0.1", port, 1000))
            return true;
        sleep_ms(100);
    }
    return false;
}

#ifdef _WIN32
static PROCESS_INFORMATION s_pi;

static bool spawn(char const* const* av)
{
    char cmd[1024];
    int  n = 0;
    for (int i = 0; av[i] != nullptr && n < (int)sizeof cmd; ++i)
        n += std::snprintf(cmd + n, sizeof cmd - (size_t)n, i == 0 ? "\"%s\"" : " \"%s\"", av[i]);
    STARTUPINFOA si;
    std::memset(&si, 0, sizeof si);
    si.cb = sizeof si;
    return CreateProcessA(nullptr, cmd, nullptr, nullptr, FALSE, 0, nullptr, nullptr, &si, &s_pi) != 0;
}

static int wait_exit()
{
    DWORD st = 255;
    WaitForSingleObject(s_pi.hProcess, 5000);
    GetExitCodeProcess(s_pi.hProcess, &st);
    CloseHandle(s_pi.hProcess);
    CloseHandle(s_pi.hThread);
    return (int)st;
}

static bool stop_server()
{
    TerminateProcess(s_pi.hProcess, 0);
    return wait_exit() == 0;
}
#else
static pid_t s_pid = -1;

static bool spawn(char const* const* av)
{
    return posix_spawn(&s_pid, av[0], nullptr, nullptr, (char* const*)av, environ) == 0;
}

static int wait_exit()
{
    int st = 0;
    waitpid(s_pid, &st, 0);
    return WIFEXITED(st) ? WEXITSTATUS(st) : 255;
}

static bool stop_server()
{
    kill(s_pid, SIGTERM);
    return wait_exit() == 0;
}
#endif

static int run_status(char const* const* av)
{
    return spawn(av) ? wait_exit() : -1;
}

int main(int argc, char** argv)
{
    if (argc < 2) {
        std::fprintf(stderr, "usage: dwtest DRIVEWIRE-SVR [PORT]   or   dwtest --echo PORT\n");
        return 2;
    }
    if (std::strcmp(argv[1], "--echo") == 0) {
        if (argc < 3 || !s_echo.listen("127.0.0.1", std::atoi(argv[2]))) {
            std::fprintf(stderr, "dwtest: cannot listen for the echo server\n");
            return 2;
        }
        for (;;) {
            echo_service();
            sleep_ms(5);
        }
    }
    char const* exe  = argv[1];
    int         port = argc > 2 ? std::atoi(argv[2]) : 6870;
    char        port_arg[32];
    std::snprintf(port_arg, sizeof port_arg, "%d", port);
    std::remove("dwt.prt");
    if (!make_image("dwt0.img", IMG0_SECTORS) || !make_image("dwt1.img", IMG1_SECTORS)) {
        std::fprintf(stderr, "dwtest: cannot write the images\n");
        return 2;
    }

    {
        char const* a1[] = { exe, "-0", "dwt0.img", nullptr };
        char const* a2[] = { exe, "-p", "6871", "-s", "COM9", nullptr };
        char const* a3[] = { exe, "--tcp-port", nullptr };
        char const* a4[] = { exe, "--no-such-option", nullptr };
        char const* a5[] = { exe, "--tcp-port=x99", nullptr };
        char const* a6[] = { exe, "--help", nullptr };
        char const* a7[] = { exe, "-s", "COM9", "--ip", nullptr };
        check(run_status(a1) == 1, "args: neither -p nor -s -> exit 1");
        check(run_status(a2) == 1, "args: both -p and -s -> exit 1");
        check(run_status(a3) == 1, "args: --tcp-port without a value -> exit 1");
        check(run_status(a4) == 1, "args: unknown long option -> exit 1");
        check(run_status(a5) == 1, "args: bad tcp port -> exit 1");
        check(run_status(a6) == 0, "args: --help -> exit 0");
        char const* a8[] = { exe, "-p", "6871", "-n", "0", nullptr };
        check(run_status(a8) == 1, "args: -n 0 -> exit 1");
        check(run_status(a7) == 1, "args: --ip without a value -> exit 1");
    }

    char const* av[] = { exe, "--tcp-port", port_arg, "--bind=127.0.0.1", "-i", "127.0.0.1", "-t", "200", "--printer", "dwt.prt",
                         "--disk0", "dwt0.img", "--read-only", "-1", "dwt1.img", nullptr };
    if (!spawn(av)) {
        std::fprintf(stderr, "dwtest: cannot start %s\n", argv[1]);
        return 2;
    }
    if (!connect_server(port)) {
        std::fprintf(stderr, "dwtest: cannot connect to %s\n", port_arg);
        stop_server();
        return 2;
    }

    uint8_t b[3 + SECTOR_SIZE];
    uint8_t w[SECTOR_SIZE];
    uint8_t f[SECTOR_SIZE];

    check(time_ok(), "TIME: 6 bytes, this year");

    req(OP_READ, 0, 5);
    check(get(b, 3 + SECTOR_SIZE) == 3 + SECTOR_SIZE && b[0] == 0
        && ((b[1] << 8) | b[2]) == checksum(b + 3, SECTOR_SIZE) && sector_is(b + 3, 5), "READ: status, checksum, data");

    req(OP_REREAD, 0, 6);
    check(get(b, 3 + SECTOR_SIZE) == 3 + SECTOR_SIZE && b[0] == 0 && sector_is(b + 3, 6), "REREAD");

    check(readex(OP_READEX, 0, IMG0_SECTORS - 1, b) == E_OK && sector_is(b, IMG0_SECTORS - 1), "READEX: last sector");
    check(readex(OP_READEX, 0, 7, b, 1) == E_CRC, "READEX: wrong checksum -> E$CRC");
    check(readex(OP_REREADEX, 0, 7, b) == E_OK && sector_is(b, 7), "REREADEX");

    for (int i = 0; i < SECTOR_SIZE; ++i)
        w[i] = (uint8_t)(255 - i);
    check(write_sector(OP_WRITE, 0, 3, w) == E_OK, "WRITE");
    check(readex(OP_READEX, 0, 3, b) == E_OK && std::memcmp(b, w, SECTOR_SIZE) == 0, "WRITE: read back");
    check(file_sector("dwt0.img", 3, f) && std::memcmp(f, w, SECTOR_SIZE) == 0, "WRITE: in the image file");
    w[0] ^= 0xFF;
    check(write_sector(OP_WRITE, 0, 4, w, 1) == E_CRC, "WRITE: wrong checksum -> E$CRC");
    check(file_sector("dwt0.img", 4, f) && sector_is(f, 4), "WRITE: wrong checksum leaves the sector");
    check(write_sector(OP_REWRITE, 0, 4, w) == E_OK && file_sector("dwt0.img", 4, f) && std::memcmp(f, w, SECTOR_SIZE) == 0, "REWRITE");

    check(readex(OP_READEX, 2, 0, b) == E_NOTRDY && all_zero(b), "READEX: no image -> zeros, E$NotRdy");
    req(OP_READ, 2, 0);
    check(get(b, 1) == 1 && b[0] == E_NOTRDY && quiet(300), "READ: no image -> E$NotRdy only");
    check(write_sector(OP_WRITE, 2, 0, w) == E_NOTRDY, "WRITE: no image -> E$NotRdy");
    check(readex(OP_READEX, 0, IMG0_SECTORS, b) == E_READ && all_zero(b), "READEX: past the end -> zeros, E$Read");
    check(readex(OP_READEX, 1, 2, b) == E_OK && sector_is(b, 2), "READEX: read-only image");
    check(write_sector(OP_WRITE, 1, 2, w) == E_WP && file_sector("dwt1.img", 2, f) && sector_is(f, 2), "WRITE: read-only image -> E$WP");

    put({ OP_NOP, OP_INIT, OP_TERM, OP_GETSTAT, 0, 0x26, OP_SETSTAT, 0, 0x2B, OP_RESET1, OP_RESET2, OP_RESET3 });
    check(quiet(400) && time_ok(), "NOP INIT TERM GETSTAT SETSTAT RESET: no reply");

    put({ OP_PRINT, 'H', OP_PRINT, 'E', OP_PRINT, 'L', OP_PRINT, 'L', OP_PRINT, 'O', OP_PRINT, '\r', OP_PRINTFLUSH });
    {
        bool ok = time_ok();
        char   p[16] = {};
        size_t n     = 0;
        FILE*  fp    = std::fopen("dwt.prt", "rb");
        if (fp != nullptr) {
            n = std::fread(p, 1, sizeof p - 1, fp);
            std::fclose(fp);
        }
        check(ok && n == 6 && std::strcmp(p, "HELLO\r") == 0, "PRINT, PRINTFLUSH");
    }

    put({ OP_NAMEOBJ_MOUNT, 3, 'a', 'b', 'c' });
    check(get(b, 1) == 1 && b[0] == 0, "NAMEOBJ_MOUNT: 0 (not supported)");

    put({ OP_READEX, 0, 0 });
    sleep_ms(500);
    check(quiet(100) && time_ok(), "READEX cut short: time-out, then in step");

    put({ OP_WRITE, 0, 0, 0, 0, 0, 0, 0, 0, 0 });
    sleep_ms(500);
    check(quiet(100) && time_ok() && file_sector("dwt0.img", 0, f) && sector_is(f, 0), "WRITE cut short, 6 zeros: dropped, then in step");

    vserial_tests(port);

    s_link.drop();
    check(connect_server(port) && time_ok(), "connect again");

    s_link.drop();
    check(stop_server(), "server stops on SIGTERM");
    std::printf("%d passed, %d failed\n", s_pass, s_fail);
    return s_fail == 0 ? 0 : 1;
}
