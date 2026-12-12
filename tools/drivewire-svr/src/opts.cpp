// opts.cpp: small getopt-like parser with long options
// SPDX-License-Identifier: BSL-1.0
#include "opts.h"

#include <cstring>

int Opts::next_long(char const* a)
{
    char const* name = a + 2;
    char const* eq   = std::strchr(name, '=');
    size_t      n    = eq != nullptr ? (size_t)(eq - name) : std::strlen(name);
    bad_ = a;
    ++idx_;
    if (longs_ == nullptr)
        return '?';
    for (OptLong const* l = longs_; l->name != nullptr; ++l) {
        if (std::strlen(l->name) != n || std::strncmp(l->name, name, n) != 0)
            continue;
        opt_ = l->code;
        if (!l->has_arg)
            return eq != nullptr ? '?' : l->code;
        if (eq != nullptr) {
            arg_ = eq + 1;
        } else if (idx_ < argc_) {
            arg_ = argv_[idx_++];
        } else {
            return ':';
        }
        return l->code;
    }
    return '?';
}

int Opts::next(char const* spec)
{
    arg_ = nullptr;
    if (idx_ >= argc_)
        return -1;
    char const* a = argv_[idx_];
    if (pos_ == 0) {
        if (a[0] != '-' || a[1] == '\0') {
            arg_ = a;
            ++idx_;
            return 0;
        }
        if (a[1] == '-') {
            if (a[2] != '\0')
                return next_long(a);
            ++idx_;
            if (idx_ >= argc_)
                return -1;
            arg_ = argv_[idx_++];
            return 0;
        }
        pos_ = 1;
    }
    bad_ = a;
    opt_ = (unsigned char)a[pos_++];
    char const* s = std::strchr(spec, opt_);
    if (opt_ == ':' || s == nullptr) {
        if (a[pos_] == '\0') {
            pos_ = 0;
            ++idx_;
        }
        return '?';
    }
    if (s[1] == ':') {
        if (a[pos_] != '\0') {
            arg_ = a + pos_;
        } else if (idx_ + 1 < argc_) {
            arg_ = argv_[++idx_];
        } else {
            pos_ = 0;
            ++idx_;
            return ':';
        }
        pos_ = 0;
        ++idx_;
        return opt_;
    }
    if (a[pos_] == '\0') {
        pos_ = 0;
        ++idx_;
    }
    return opt_;
}
