// tcp.cpp: tcp link (winsock / BSD sockets)
// SPDX-License-Identifier: BSL-1.0
#include "tcp.h"

#include <cstdio>
#include <cstring>

#ifdef _WIN32
#include <winsock2.h>
#include <ws2tcpip.h>
typedef SOCKET sock_t;
typedef int    sock_len_t;
static int  sock_err() { return WSAGetLastError(); }
static bool sock_retry(int e) { return e == WSAEINTR || e == WSAEWOULDBLOCK; }
static void sock_close(sock_t s) { closesocket(s); }
static bool sock_nonblock(sock_t s, bool on)
{
    u_long v = on ? 1 : 0;
    return ioctlsocket(s, FIONBIO, &v) == 0;
}
static bool sock_inprogress(int e) { return e == WSAEWOULDBLOCK || e == WSAEINPROGRESS; }
#define SEND_FLAGS 0
#else
#include <arpa/inet.h>
#include <fcntl.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <sys/select.h>
#include <sys/socket.h>
#include <unistd.h>
#include <cerrno>
typedef int       sock_t;
typedef socklen_t sock_len_t;
static int  sock_err() { return errno; }
static bool sock_retry(int e) { return e == EINTR || e == EAGAIN; }
static void sock_close(sock_t s) { ::close(s); }
static bool sock_nonblock(sock_t s, bool on)
{
    int f = fcntl(s, F_GETFL, 0);
    if (f < 0)
        return false;
    return fcntl(s, F_SETFL, on ? (f | O_NONBLOCK) : (f & ~O_NONBLOCK)) == 0;
}
static bool sock_inprogress(int e) { return e == EINPROGRESS; }
#define SEND_FLAGS MSG_NOSIGNAL
#endif

static int wait_sock(sock_t s, bool wr, int timeout_ms)
{
    fd_set fs;
    FD_ZERO(&fs);
    FD_SET(s, &fs);
    struct timeval tv;
    struct timeval* tp = nullptr;
    if (timeout_ms >= 0) {
        tv.tv_sec  = timeout_ms / 1000;
        tv.tv_usec = (timeout_ms % 1000) * 1000;
        tp = &tv;
    }
    int r = select((int)s + 1, wr ? nullptr : &fs, wr ? &fs : nullptr, nullptr, tp);
    if (r < 0)
        return sock_retry(sock_err()) ? 0 : -1;
    return r;
}

static void sock_tune(sock_t s)
{
    int one = 1;
    setsockopt(s, IPPROTO_TCP, TCP_NODELAY, (char const*)&one, sizeof one);
}

bool TcpLink::startup()
{
#ifdef _WIN32
    static bool s_done = false;
    if (!s_done) {
        WSADATA wd;
        if (WSAStartup(MAKEWORD(2, 2), &wd) != 0)
            return false;
        s_done = true;
    }
#endif
    return true;
}

TcpLink::TcpLink() : ls_(bad_sock), cs_(bad_sock) {}

TcpLink::~TcpLink() { close(); }

bool TcpLink::listen(char const* addr, int port)
{
    if (!startup())
        return false;
    sock_t s = socket(AF_INET, SOCK_STREAM, 0);
    if ((intptr_t)s == bad_sock)
        return false;
    int one = 1;
    setsockopt(s, SOL_SOCKET, SO_REUSEADDR, (char const*)&one, sizeof one);
    struct sockaddr_in sa;
    std::memset(&sa, 0, sizeof sa);
    sa.sin_family = AF_INET;
    sa.sin_port   = htons((unsigned short)port);
    if (inet_pton(AF_INET, addr, &sa.sin_addr) != 1
        || bind(s, (struct sockaddr*)&sa, sizeof sa) != 0
        || ::listen(s, 1) != 0)
    {
        sock_close(s);
        return false;
    }
    ls_ = (intptr_t)s;
    return true;
}

bool TcpLink::connect(char const* host, int port, int timeout_ms)
{
    if (!startup())
        return false;
    char ps[16];
    std::snprintf(ps, sizeof ps, "%d", port);
    struct addrinfo hint;
    std::memset(&hint, 0, sizeof hint);
    hint.ai_family   = AF_INET;
    hint.ai_socktype = SOCK_STREAM;
    struct addrinfo* ai = nullptr;
    if (getaddrinfo(host, ps, &hint, &ai) != 0 || ai == nullptr)
        return false;
    sock_t s = socket(ai->ai_family, ai->ai_socktype, ai->ai_protocol);
    bool ok = (intptr_t)s != bad_sock;
    if (ok) {
        sock_nonblock(s, true);
        if (::connect(s, ai->ai_addr, (sock_len_t)ai->ai_addrlen) != 0) {
            ok = sock_inprogress(sock_err()) && wait_sock(s, true, timeout_ms) > 0;
            if (ok) {
                int e = 0;
                sock_len_t el = sizeof e;
                ok = getsockopt(s, SOL_SOCKET, SO_ERROR, (char*)&e, &el) == 0 && e == 0;
            }
        }
        if (ok) {
            sock_nonblock(s, false);
            sock_tune(s);
        } else {
            sock_close(s);
        }
    }
    freeaddrinfo(ai);
    if (!ok)
        return false;
    drop();
    cs_ = (intptr_t)s;
    return true;
}

bool TcpLink::ready(int timeout_ms)
{
    if (cs_ != bad_sock)
        return true;
    if (ls_ == bad_sock)
        return false;
    if (wait_sock((sock_t)ls_, false, timeout_ms) <= 0)
        return false;
    sock_t c = accept((sock_t)ls_, nullptr, nullptr);
    if ((intptr_t)c == bad_sock)
        return false;
    sock_tune(c);
    cs_ = (intptr_t)c;
    return true;
}

int TcpLink::read(uint8_t* buf, int len, int timeout_ms)
{
    if (cs_ == bad_sock)
        return -1;
    int r = wait_sock((sock_t)cs_, false, timeout_ms);
    if (r <= 0)
        return r;
    int n = (int)recv((sock_t)cs_, (char*)buf, len, 0);
    if (n > 0)
        return n;
    if (n < 0 && sock_retry(sock_err()))
        return 0;
    return -1;
}

bool TcpLink::write(uint8_t const* buf, int len)
{
    if (cs_ == bad_sock)
        return false;
    while (len > 0) {
        int n = (int)send((sock_t)cs_, (char const*)buf, len, SEND_FLAGS);
        if (n < 0) {
            if (sock_retry(sock_err()))
                continue;
            return false;
        }
        buf += n;
        len -= n;
    }
    return true;
}

void TcpLink::drop()
{
    if (cs_ != bad_sock)
        sock_close((sock_t)cs_);
    cs_ = bad_sock;
}

void TcpLink::close()
{
    drop();
    if (ls_ != bad_sock)
        sock_close((sock_t)ls_);
    ls_ = bad_sock;
}
