// vgafont - the 8x16 font (vgafont16) of SeaBIOS vgasrc/vgafonts.c as NASM db lines
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

int main(int argc, char* argv[])
{
    if (argc != 3) {
        std::fprintf(stderr, "usage: vgafont vgafonts.c out.inc\n");
        return 1;
    }
    FILE* fp = std::fopen(argv[1], "rb");
    if (!fp) {
        std::fprintf(stderr, "vgafont: cannot read %s\n", argv[1]);
        return 1;
    }
    std::string src;
    char buf[4096];
    size_t n;
    while ((n = std::fread(buf, 1, sizeof buf, fp)) > 0)
        src.append(buf, n);
    std::fclose(fp);

    size_t p = src.find("vgafont16[");
    if (p == std::string::npos || (p = src.find('{', p)) == std::string::npos) {
        std::fprintf(stderr, "vgafont: no vgafont16\n");
        return 1;
    }
    size_t e = src.find("};", p);
    std::vector<unsigned> v;
    for (size_t i = p; i < e; ++i) {
        if (src[i] == '0' && (src[i + 1] == 'x' || src[i + 1] == 'X')) {
            char* q;
            v.push_back((unsigned)std::strtoul(src.c_str() + i, &q, 16));
            i = q - src.c_str() - 1;
        }
    }
    if (v.size() != 256 * 16) {
        std::fprintf(stderr, "vgafont: %u bytes, not 4096\n", (unsigned)v.size());
        return 1;
    }
    FILE* fo = std::fopen(argv[2], "wb");
    if (!fo) {
        std::fprintf(stderr, "vgafont: cannot write %s\n", argv[2]);
        return 1;
    }
    std::fprintf(fo, "; vgafont16 of SeaBIOS vgasrc/vgafonts.c (fntcol16.zip, Joseph Gil: public domain)\n");
    std::fprintf(fo, "vgafont16:\n");
    for (unsigned c = 0; c < 256; ++c) {
        std::fprintf(fo, "        db      ");
        for (unsigned r = 0; r < 16; ++r)
            std::fprintf(fo, "%03Xh%s", v[c * 16 + r], r < 15 ? "," : "");
        std::fprintf(fo, "\n");
    }
    std::fclose(fo);
    return 0;
}
