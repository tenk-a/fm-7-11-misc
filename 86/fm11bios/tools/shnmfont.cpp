// shnmfont - the 8x16 JIS X 0201 glyphs (5Ch 7Eh A1h-DFh) of Shinonome 16/hankaku as NASM db lines
#include <cstdio>
#include <cstdlib>
#include <cstring>

int main(int argc, char* argv[])
{
    if (argc != 3) {
        std::fprintf(stderr, "usage: shnmfont font_src_diff.bit out.inc\n");
        return 1;
    }
    FILE* fp = std::fopen(argv[1], "rb");
    if (!fp) {
        std::fprintf(stderr, "shnmfont: cannot read %s\n", argv[1]);
        return 1;
    }
    static unsigned char gl[256][16];
    static bool has[256];
    char line[256];
    int code = -1;
    int row = -1;
    while (std::fgets(line, sizeof line, fp)) {
        if (std::strncmp(line, "ENCODING ", 9) == 0) {
            code = std::atoi(line + 9);
        } else if (std::strncmp(line, "BITMAP", 6) == 0) {
            row = 0;
        } else if (std::strncmp(line, "ENDCHAR", 7) == 0) {
            if (code >= 0 && code < 256 && row == 16)
                has[code] = true;
            code = -1;
            row = -1;
        } else if (row >= 0 && row < 16 && code >= 0 && code < 256) {
            unsigned char b = 0;
            for (int i = 0; i < 8; ++i) {
                if (line[i] == '@')
                    b |= 0x80 >> i;
            }
            gl[code][row++] = b;
        }
    }
    std::fclose(fp);

    int want[65];
    int n = 0;
    want[n++] = 0x5C;
    want[n++] = 0x7E;
    for (int c = 0xA1; c <= 0xDF; ++c)
        want[n++] = c;
    for (int i = 0; i < n; ++i) {
        if (!has[want[i]]) {
            std::fprintf(stderr, "shnmfont: no glyph %02Xh\n", want[i]);
            return 1;
        }
    }

    FILE* op = std::fopen(argv[2], "wb");
    if (!op) {
        std::fprintf(stderr, "shnmfont: cannot write %s\n", argv[2]);
        return 1;
    }
    std::fprintf(op, "; the 8x16 JIS X 0201 glyphs of Shinonome 16/hankaku (efont, public domain): code, 16 rasters\n");
    std::fprintf(op, "shnm16:\n");
    for (int i = 0; i < n; ++i) {
        std::fprintf(op, "        db      0%02Xh", want[i]);
        for (int r = 0; r < 16; ++r)
            std::fprintf(op, ", 0%02Xh", gl[want[i]][r]);
        std::fprintf(op, "\n");
    }
    std::fprintf(op, "shnm16n equ     %d\n", n);
    std::fclose(op);
    return 0;
}
