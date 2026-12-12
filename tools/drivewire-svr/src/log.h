// log.h: leveled log to stderr and an optional file, hex dump
// SPDX-License-Identifier: BSL-1.0
#pragma once

#include <cstdint>

void log_level(int level);
int  log_level();
bool log_file(char const* path);
void log_close();
void log_printf(int level, char const* fmt, ...)
#ifdef __GNUC__
    __attribute__((format(printf, 2, 3)))
#endif
    ;
void log_hex(int level, char const* tag, uint8_t const* p, int n);
