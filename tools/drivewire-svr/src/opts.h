// opts.h: small getopt-like parser ("-xVAL", "-x VAL", "--name=VAL", "--name VAL")
// SPDX-License-Identifier: BSL-1.0
#pragma once

struct OptLong {
    char const* name;
    bool        has_arg;
    int         code;
};

class Opts {
public:
    Opts(int argc, char** argv, OptLong const* longs = nullptr)
        : argc_(argc), argv_(argv), longs_(longs), idx_(1), pos_(0), arg_(nullptr), opt_(0), bad_(nullptr) {}
    int         next(char const* spec);
    char const* arg() const { return arg_; }
    int         opt() const { return opt_; }
    char const* bad() const { return bad_; }

private:
    int next_long(char const* a);

    int            argc_;
    char**         argv_;
    OptLong const* longs_;
    int            idx_;
    int            pos_;
    char const*    arg_;
    int            opt_;
    char const*    bad_;
};
