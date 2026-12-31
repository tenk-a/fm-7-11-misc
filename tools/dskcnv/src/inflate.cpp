/* inflate.cpp - raw deflate data (RFC 1951) */
#include <string.h>
#include "disk.h"

class Inflate {
public:
    Inflate(uint8_t const* in, size_t inLen, uint8_t* out, size_t outLen)
        : in_(in), out_(out), inLen_(inLen), outLen_(outLen), at_(0), pos_(0), hold_(0), held_(0) {}
    bool run();

private:
    struct Huff { short count[16], symbol[288]; };
    bool bits(int n, int& v);
    static bool build(Huff& h, uint8_t const* len, int n);
    bool decode(Huff const& h, int& sym);
    bool stored();
    bool tables(Huff& lit, Huff& dist);
    bool codes(Huff const& lit, Huff const& dist);

    uint8_t const* in_;
    uint8_t*       out_;
    size_t         inLen_, outLen_, at_, pos_;
    uint32_t       hold_;
    int            held_;
};

bool Inflate::bits(int n, int& v)
{
    while (held_ < n) {
        if (at_ >= inLen_) return false;
        hold_ |= (uint32_t)in_[at_++] << held_;
        held_ += 8;
    }
    v = (int)(hold_ & ((1u << n) - 1));
    hold_ >>= n;
    held_ -= n;
    return true;
}

bool Inflate::build(Huff& h, uint8_t const* len, int n)
{
    int off[16], left = 1;
    memset(&h, 0, sizeof h);
    for (int i = 0; i < n; ++i) ++h.count[len[i]];
    h.count[0] = 0;
    off[1] = 0;
    for (int i = 1; i < 16; ++i) {
        left = left * 2 - h.count[i];
        if (left < 0) return false;
        if (i < 15) off[i + 1] = off[i] + h.count[i];
    }
    for (int i = 0; i < n; ++i)
        if (len[i]) h.symbol[off[len[i]]++] = (short)i;
    return true;
}

bool Inflate::decode(Huff const& h, int& sym)
{
    int code = 0, first = 0, index = 0;
    for (int n = 1; n < 16; ++n) {
        int b;
        if (!bits(1, b)) return false;
        code |= b;
        if (code - first < h.count[n]) {
            sym = h.symbol[index + code - first];
            return true;
        }
        index += h.count[n];
        first = (first + h.count[n]) * 2;
        code *= 2;
    }
    return false;
}

bool Inflate::stored()
{
    hold_ = 0;
    held_ = 0;
    if (at_ + 4 > inLen_) return false;
    size_t n = le16(in_ + at_);
    if ((n ^ le16(in_ + at_ + 2)) != 0xFFFF) return false;
    at_ += 4;
    if (n > inLen_ - at_ || n > outLen_ - pos_) return false;
    if (n) memcpy(out_ + pos_, in_ + at_, n);
    at_ += n;
    pos_ += n;
    return true;
}

bool Inflate::tables(Huff& lit, Huff& dist)
{
    static uint8_t const order[19] = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 };
    uint8_t len[320] = { 0 };
    int nl, nd, nc, v;
    if (!bits(5, nl) || !bits(5, nd) || !bits(4, nc)) return false;
    nl += 257;
    nd += 1;
    for (int i = 0; i < nc + 4; ++i) {
        if (!bits(3, v)) return false;
        len[order[i]] = (uint8_t)v;
    }
    if (nl > 286 || !build(lit, len, 19)) return false;
    memset(len, 0, sizeof len);
    for (int i = 0; i < nl + nd;) {
        int sym, rep = 1, val = 0;
        if (!decode(lit, sym)) return false;
        if (sym < 16) {
            val = sym;
        } else if (sym == 16) {
            if (!i || !bits(2, rep)) return false;
            val = len[i - 1];
            rep += 3;
        } else {
            if (!bits(sym == 17 ? 3 : 7, rep)) return false;
            rep += sym == 17 ? 3 : 11;
        }
        if (i + rep > nl + nd) return false;
        while (rep--) len[i++] = (uint8_t)val;
    }
    return build(lit, len, nl) && build(dist, len + nl, nd);
}

bool Inflate::codes(Huff const& lit, Huff const& dist)
{
    for (;;) {
        int sym, x;
        if (!decode(lit, sym)) return false;
        if (sym == 256) return true;
        if (sym < 256) {
            if (pos_ >= outLen_) return false;
            out_[pos_++] = (uint8_t)sym;
            continue;
        }
        int len = 258, ds;
        if (sym > 285) return false;
        sym -= 257;
        if (sym < 8) {
            len = sym + 3;
        } else if (sym < 28) {
            int e = sym / 4 - 1;
            if (!bits(e, x)) return false;
            len = ((4 + sym % 4) << e) + 3 + x;
        }
        if (!decode(dist, ds) || ds > 29) return false;
        size_t d = (size_t)ds + 1;
        if (ds >= 4) {
            int e = ds / 2 - 1;
            if (!bits(e, x)) return false;
            d = ((size_t)(2 + ds % 2) << e) + 1 + (size_t)x;
        }
        if (d > pos_ || (size_t)len > outLen_ - pos_) return false;
        for (; len; --len, ++pos_) out_[pos_] = out_[pos_ - d];
    }
}

bool Inflate::run()
{
    int last = 0, type;
    while (!last) {
        Huff lit, dist;
        if (!bits(1, last) || !bits(2, type) || type == 3) return false;
        if (type == 0) {
            if (!stored()) return false;
            continue;
        }
        if (type == 1) {
            uint8_t len[288];
            for (int i = 0; i < 288; ++i) len[i] = (uint8_t)(i < 144 ? 8 : i < 256 ? 9 : i < 280 ? 7 : 8);
            build(lit, len, 288);
            memset(len, 5, 30);
            build(dist, len, 30);
        } else if (!tables(lit, dist)) {
            return false;
        }
        if (!codes(lit, dist)) return false;
    }
    return pos_ == outLen_;
}

bool inflate(uint8_t const* in, size_t inLen, uint8_t* out, size_t outLen) { return Inflate(in, inLen, out, outLen).run(); }
