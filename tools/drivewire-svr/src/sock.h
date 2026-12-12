// sock.h: non-blocking tcp sockets for many peers (connect, listen, accept, send, recv)
// SPDX-License-Identifier: BSL-1.0
#pragma once

#include <cstddef>
#include <cstdint>

namespace sock {

using Handle = intptr_t;
constexpr Handle BAD = -1;

bool   startup();
Handle connect_start(char const* host, int port);
int    connect_check(Handle s);
Handle listen(char const* addr, int port);
Handle accept(Handle ls, char* peer, size_t peer_sz);
int    recv(Handle s, uint8_t* p, int n);
int    send(Handle s, uint8_t const* p, int n);
void   close(Handle s);

}
