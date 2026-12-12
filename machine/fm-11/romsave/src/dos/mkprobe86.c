/* mkprobe86 - make 8088 boot probe 2HD disk images */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define IMGSIZE 1021696L

int main(int argc, char **argv)
{
    FILE *fp;
    static unsigned char img[IMGSIZE], prog[IMGSIZE];
    size_t n, at;
    int t, i, s;
    char const* layout = argc > 3 ? argv[3] : "a";

    if (argc < 3) {
        fputs("usage: mkprobe86 PROGRAM.bin OUT.2hd [LAYOUT]\n", stderr);
        return 1;
    }
    fp = fopen(argv[1], "rb");
    if (!fp) { fprintf(stderr, "mkprobe86: cannot open %s\n", argv[1]); return 1; }
    n = fread(prog, 1, sizeof prog, fp);
    fclose(fp);
    memset(img, 0xE5, sizeof img);
    for (s = 0; s < 26; ++s)
        for (i = 0; i < 128; ++i) img[s * 128 + i] = (unsigned char)(s + 1);
    for (t = 0; t < 153; ++t)
        for (s = 0; s < 26; ++s) {
            size_t o = 3328 + (size_t)(t * 26 + s) * 256;
            for (i = 0; i < 256; ++i) img[o + i] = (unsigned char)(s + 1);
        }
    at = strcmp(layout, "a") == 0 ? 0 : 3328;
    if (at + n > sizeof img) { fputs("mkprobe86: program too large\n", stderr); return 1; }
    memcpy(img + at, prog, n);
    fp = fopen(argv[2], "wb");
    if (!fp || fwrite(img, 1, sizeof img, fp) != sizeof img) { fprintf(stderr, "mkprobe86: cannot write %s\n", argv[2]); return 1; }
    fclose(fp);
    printf("%s %lu bytes of program, layout %s\n", argv[2], (unsigned long)n, layout);
    return 0;
}
