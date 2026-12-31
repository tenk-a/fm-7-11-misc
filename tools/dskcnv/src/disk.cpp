/* disk.cpp - a disk in memory: sectors in order, with the error and missing ones marked */
#include <string.h>
#include <algorithm>
#include "disk.h"

std::string Geo::text() const
{
    if (!valid()) return "flat";
    std::string s = strfmt("%d cylinders x %d x %d x %d", cyls, heads, spt, bps);
    if (spt0) s += strfmt(" (track 0: %d x %d)", spt0, bps0);
    return s;
}

void Disk::init(Geo const& g, uint8_t fill)
{
    geo_ = g;
    data_.assign((size_t)g.bytes(), fill);
}

void Disk::initFlat(int64_t size)
{
    geo_ = Geo();
    data_.assign((size_t)size, 0);
}

int Disk::flag(int64_t pos, size_t n) const
{
    if (pos < 0 || pos + (int64_t)n > size()) return SEC_MISSING;
    if (bad_.empty() || !n) return SEC_OK;
    int f = SEC_OK;
    for (size_t i = (size_t)pos / UNIT; i <= ((size_t)pos + n - 1) / UNIT; ++i) f = std::max(f, (int)bad_[i]);
    return f;
}

int Disk::read(int64_t pos, void* buf, size_t n) const
{
    size_t k = pos < 0 || pos >= size() ? 0 : (size_t)std::min<int64_t>((int64_t)n, size() - pos);
    memset(buf, 0, n);
    if (k) memcpy(buf, &data_[(size_t)pos], k);
    return flag(pos, n);
}

void Disk::write(int64_t pos, void const* buf, size_t n)
{
    if (pos < 0 || pos + (int64_t)n > size()) fail("write past the end of the disk (byte %lld)", (long long)pos);
    if (n) memcpy(&data_[(size_t)pos], buf, n);
}

void Disk::setBad(int64_t pos, size_t n, int kind)
{
    if (pos < 0 || pos >= size() || !n) return;
    if (bad_.empty()) bad_.assign(data_.size() / UNIT + 1, SEC_OK);
    size_t e = std::min(((size_t)pos + n - 1) / UNIT, bad_.size() - 1);
    for (size_t i = (size_t)pos / UNIT; i <= e; ++i) bad_[i] = (uint8_t)std::max((int)bad_[i], kind);
}

int Disk::countBad(int kind) const
{
    int n = 0;
    if (!geo_.valid()) {
        for (size_t i = 0; i < bad_.size(); ++i) n += bad_[i] == kind;
        return n;
    }
    for (int t = 0; t < geo_.tracks(); ++t)
        for (int s = 0; s < geo_.secs(t); ++s)
            n += flag(geo_.trackPos(t) + (int64_t)s * geo_.size(t), (size_t)geo_.size(t)) == kind;
    return n;
}

std::string Disk::where(int64_t pos) const
{
    if (!geo_.valid() || pos >= geo_.bytes()) return strfmt("byte %lld", (long long)pos);
    int t = 0;
    while (t + 1 < geo_.tracks() && geo_.trackPos(t + 1) <= pos) ++t;
    return strfmt("C%d H%d R%d", t / geo_.heads, t % geo_.heads, (int)((pos - geo_.trackPos(t)) / geo_.size(t)) + 1);
}

void Disk::applyImh(Bytes const& text, std::string const& name, int sectorBytes)
{
    std::vector<uint8_t> v;
    for (size_t i = 0; i < text.size(); ++i) {
        int c = text[i];
        if (c == '.' || c == 'x' || c == 'X') v.push_back(c != '.');
    }
    imhName_ = name;
    if (v.empty()) return;
    std::vector<std::pair<int64_t, int> > secs;
    if (geo_.valid())
        for (int t = 0; t < geo_.tracks(); ++t)
            for (int s = 0; s < geo_.secs(t); ++s) {
                int64_t p = geo_.trackPos(t) + (int64_t)s * geo_.size(t);
                if (flag(p, (size_t)geo_.size(t)) != SEC_MISSING) secs.push_back(std::make_pair(p, geo_.size(t)));
            }
    if (sectorBytes || secs.size() != v.size()) {
        int64_t ss = sectorBytes ? sectorBytes : size() / (int64_t)v.size();
        if (ss < 128 || ss > 8192 || !isPow2((uint32_t)ss) || (!sectorBytes && ss * (int64_t)v.size() != size())) {
            if (!secs.empty() && secs.size() > v.size()) {
                secs.resize(v.size());
                ss = 0;
            } else {
                warn("warning: %s has %d sectors, the image %lld bytes: assuming 256-byte sectors", name.c_str(), (int)v.size(), (long long)size());
                ss = 256;
            }
        }
        if (ss) {
            secs.clear();
            for (size_t i = 0; i < v.size(); ++i) secs.push_back(std::make_pair((int64_t)i * ss, (int)ss));
        }
    }
    for (size_t i = 0; i < v.size(); ++i) {
        if (!v[i]) continue;
        ++badCount_;
        setBad(secs[i].first, (size_t)secs[i].second, SEC_ERROR);
    }
}
