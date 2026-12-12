// sock.cpp: non-blocking tcp sockets (winsock / BSD sockets)
// SPDX-License-Identifier: BSL-1.0
#include "sock.h"

#include <cstdio>
#include <cstring>

#ifdef _WIN32
#include <winsock2.h>
#include <ws2tcpip.h>
typedef SOCKET native_t;
typedef int    len_t;
static int  last_err() { return WSAGetLastError(); }
static bool would_block(int e) { return e == WSAEWOULDBLOCK || e == WSAEINTR; }
static bool in_progress(int e) { return e == WSAEWOULDBLOCK || e == WSAEINPROGRESS; }
static void close_native(native_t s) { closesocket(s); }
static bool set_nonblock(native_t s)
{
    u_long v = 1;
    return ioctlsocket(s, FIONBIO, &v) == 0;
}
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
typedef int       native_t;
typedef socklen_t len_t;
static int  last_err() { return errno; }
static bool would_block(int e) { return e == EAGAIN || e == EWOULDBLOCK || e == EINTR; }
static bool in_progress(int e) { return e == EINPROGRESS; }
static void close_native(native_t s) { ::close(s); }
static bool set_nonblock(native_t s)
{
    int f = fcntl(s, F_GETFL, 0);
    return f >= 0 && fcntl(s, F_SETFL, f | O_NONBLOCK) == 0;
}
#define SEND_FLAGS MSG_NOSIGNAL
#endif

namespace sock {

static native_t nat(Handle s) { return (native_t)s; }

static void tune(native_t s)
{
    int one = 1;
    setsockopt(s, IPPROTO_TCP, TCP_NODELAY, (char const*)&one, sizeof one);
}

bool startup()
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

Handle connect_start(char const* host, int port)
{
    if (!startup())
        return BAD;
    char ps[16];
    std::snprintf(ps, sizeof ps, "%d", port);
    struct addrinfo hint;
    std::memset(&hint, 0, sizeof hint);
    hint.ai_family   = AF_INET;
    hint.ai_socktype = SOCK_STREAM;
    struct addrinfo* ai = nullptr;
    if (getaddrinfo(host, ps, &hint, &ai) != 0 || ai == nullptr)
        return BAD;
    native_t s  = socket(ai->ai_family, ai->ai_socktype, ai->ai_protocol);
    Handle   h  = (Handle)s;
    if (h != BAD) {
        if (!set_nonblock(s)
            || (::connect(s, ai->ai_addr, (len_t)ai->ai_addrlen) != 0 && !in_progress(last_err())))
        {
            close_native(s);
            h = BAD;
        }
    }
    freeaddrinfo(ai);
    if (h != BAD)
        tune(s);
    return h;
}

int connect_check(Handle h)
{
    native_t s = nat(h);
    fd_set   wf, ef;
    FD_ZERO(&wf);
    FD_ZERO(&ef);
    FD_SET(s, &wf);
    FD_SET(s, &ef);
    struct timeval tv = { 0, 0 };
    int r = select((int)s + 1, nullptr, &wf, &ef, &tv);
    if (r < 0)
        return would_block(last_err()) ? 0 : -1;
    if (r == 0)
        return 0;
    if (FD_ISSET(s, &ef))
        return -1;
    int   e  = 0;
    len_t el = sizeof e;
    if (getsockopt(s, SOL_SOCKET, SO_ERROR, (char*)&e, &el) != 0 || e != 0)
        return -1;
    return 1;
}

Handle listen(char const* addr, int port)
{
    if (!startup())
        return BAD;
    native_t s = socket(AF_INET, SOCK_STREAM, 0);
    if ((Handle)s == BAD)
        return BAD;
    int one = 1;
    setsockopt(s, SOL_SOCKET, SO_REUSEADDR, (char const*)&one, sizeof one);
    struct sockaddr_in sa;
    std::memset(&sa, 0, sizeof sa);
    sa.sin_family = AF_INET;
    sa.sin_port   = htons((unsigned short)port);
    if (inet_pton(AF_INET, addr, &sa.sin_addr) != 1
        || bind(s, (struct sockaddr*)&sa, sizeof sa) != 0
        || ::listen(s, 4) != 0
        || !set_nonblock(s))
    {
        close_native(s);
        return BAD;
    }
    return (Handle)s;
}

Handle accept(Handle ls, char* peer, size_t peer_sz)
{
    struct sockaddr_in sa;
    len_t    sl = sizeof sa;
    native_t s  = ::accept(nat(ls), (struct sockaddr*)&sa, &sl);
    if ((Handle)s == BAD)
        return BAD;
    if (!set_nonblock(s)) {
        close_native(s);
        return BAD;
    }
    tune(s);
    if (peer != nullptr && peer_sz > 0) {
        if (inet_ntop(AF_INET, &sa.sin_addr, peer, (len_t)peer_sz) == nullptr)
            std::snprintf(peer, peer_sz, "?");
    }
    return (Handle)s;
}

int recv(Handle s, uint8_t* p, int n)
{
    int r = (int)::recv(nat(s), (char*)p, n, 0);
    if (r > 0)
        return r;
    if (r < 0 && would_block(last_err()))
        return 0;
    return -1;
}

int send(Handle s, uint8_t const* p, int n)
{
    int r = (int)::send(nat(s), (char const*)p, n, SEND_FLAGS);
    if (r >= 0)
        return r;
    return would_block(last_err()) ? 0 : -1;
}

void close(Handle s)
{
    if (s != BAD)
        close_native(nat(s));
}

}
