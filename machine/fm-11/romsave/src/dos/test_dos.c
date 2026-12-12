// test_dos.c: software 8086 (Unicorn) test of SAVESUB.COM and SAVEBIOS.COM
// usage: test_dos DIR [SUBSYS11.ROM]  (DIR has the two .COM; needs libunicorn)
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unicorn/unicorn.h>

#define SEG         0x1000
#define BASE        (SEG * 16L)
#define CF          1
#define HANDLE      5
#define SUB_SIZE    20480
#define COM_MAX     0xFE00L
#define FILE_MAX    0x10000L

typedef struct Fm11Io {
    uint8_t const*  subrom;
    long            subsize;
    uint8_t         shram[128];
    int             halted;
    int             busy;
    int             pending;
    int             copies;
} Fm11Io;

typedef struct Run {
    Fm11Io          io;
    char            name[41];
    uint8_t         data[FILE_MAX];
    long            size;
    int             created;
    int             exit_code;
} Run;

static unsigned long s_rnd = 1;

static void die(char const* fmt, ...)
{
    va_list ap;

    va_start(ap, fmt);
    fprintf(stderr, "test_dos: ");
    vfprintf(stderr, fmt, ap);
    fprintf(stderr, "\n");
    va_end(ap);
    exit(1);
}

static void chk(uc_err e)
{
    if (e != UC_ERR_OK)
        die("unicorn: %s", uc_strerror(e));
}

static void io_execute(Fm11Io* io)
{
    uint8_t* s = io->shram;

    io->pending = 0;
    if (s[2] == 0x3F && memcmp(s + 3, "YAMAUCHI", 8) == 0 && s[11] == 0x91 && s[18] == 0x90) {
        unsigned src = (s[12] << 8) | s[13];
        unsigned dst = (s[14] << 8) | s[15];
        unsigned n = (s[16] << 8) | s[17];
        unsigned i;

        if (dst != 0x9FC0 || n != 64)
            die("sub copy to %04x, %u bytes", dst, n);
        for (i = 0; i < n; i++) {
            unsigned a = src + i;

            s[0x40 + i] = 0;
            if (a >= 0xB000 && a <= 0xFFFF) {
                if ((long)(a - 0xB000) >= io->subsize)
                    die("the sub ROM file is short");
                s[0x40 + i] = io->subrom[a - 0xB000];
            }
        }
        io->copies++;
    } else if (s[2] != 0x03) {
        die("unexpected sub command %02x", s[2]);
    }
}

static unsigned io_inb(Fm11Io* io, unsigned port)
{
    if (port == 0xFD05) {
        if (io->busy > 0) {
            if (--io->busy == 0 && io->pending)
                io_execute(io);
            return 0x80;
        }
        return io->halted ? 0x80 : 0x00;
    }
    if (port >= 0xFC80 && port <= 0xFCFF) {
        if (!io->halted)
            die("shared RAM read while the sub CPU runs");
        return io->shram[port - 0xFC80];
    }
    return 0xFF;
}

static void io_outb(Fm11Io* io, unsigned port, unsigned v)
{
    if (port == 0xFD05) {
        if (v & 0x80) {
            if (io->busy != 0)
                die("halt request while busy");
            io->halted = 1;
        } else if (io->halted && !io->busy) {
            io->halted = 0;
            io->pending = 1;
            io->busy = 3;
        }
        return;
    }
    if (port >= 0xFC80 && port <= 0xFCFF) {
        if (!io->halted)
            die("shared RAM write while the sub CPU runs");
        io->shram[port - 0xFC80] = (uint8_t)v;
    }
}

static unsigned reg(uc_engine* uc, int id)
{
    uint16_t v = 0;

    chk(uc_reg_read(uc, id, &v));
    return v;
}

static void setreg(uc_engine* uc, int id, unsigned val)
{
    uint16_t v = (uint16_t)val;

    chk(uc_reg_write(uc, id, &v));
}

static void on_intr(uc_engine* uc, uint32_t intno, void* user)
{
    Run* r = (Run*)user;
    unsigned ax, cx, fl;
    long addr;

    if (intno != 0x21)
        die("INT %02xh", (unsigned)intno);
    ax = reg(uc, UC_X86_REG_AX);
    fl = reg(uc, UC_X86_REG_FLAGS);
    addr = reg(uc, UC_X86_REG_DS) * 16L + reg(uc, UC_X86_REG_DX);
    switch (ax >> 8) {
    case 0x3C:
        chk(uc_mem_read(uc, addr, r->name, 40));
        r->name[40] = 0;
        r->size = 0;
        r->created = 1;
        setreg(uc, UC_X86_REG_AX, HANDLE);
        fl &= ~CF;
        break;
    case 0x40:
        cx = reg(uc, UC_X86_REG_CX);
        if (!r->created || reg(uc, UC_X86_REG_BX) != HANDLE)
            die("write to the handle %u", reg(uc, UC_X86_REG_BX));
        if (r->size + cx > FILE_MAX)
            die("the file is too long");
        chk(uc_mem_read(uc, addr, r->data + r->size, cx));
        r->size += cx;
        setreg(uc, UC_X86_REG_AX, cx);
        fl &= ~CF;
        break;
    case 0x3E:
        fl &= ~CF;
        break;
    case 0x09:
        break;
    case 0x4C:
        r->exit_code = ax & 0xFF;
        uc_emu_stop(uc);
        break;
    default:
        die("INT 21h AH=%02x", ax >> 8);
        break;
    }
    setreg(uc, UC_X86_REG_FLAGS, fl);
}

static uint32_t on_in(uc_engine* uc, uint32_t port, int size, void* user)
{
    (void)uc;
    (void)size;
    return io_inb(&((Run*)user)->io, port);
}

static void on_out(uc_engine* uc, uint32_t port, int size, uint32_t value, void* user)
{
    (void)uc;
    (void)size;
    io_outb(&((Run*)user)->io, port, value & 0xFF);
}

static void run(Run* r, uint8_t const* com, long comsize, char const* tail, uint8_t const* subrom, long subsize,
                uint8_t const* bios, long biossize)
{
    uc_engine* uc;
    uc_hook h1, h2, h3;
    uint8_t cmd[128];
    size_t n = strlen(tail);

    memset(r, 0, sizeof *r);
    r->io.subrom = subrom;
    r->io.subsize = subsize;
    r->exit_code = -1;
    chk(uc_open(UC_ARCH_X86, UC_MODE_16, &uc));
    chk(uc_mem_map(uc, 0, 0x100000, UC_PROT_ALL));
    chk(uc_mem_write(uc, BASE + 0x100, com, comsize));
    cmd[0] = (uint8_t)(n + 1);
    cmd[1] = ' ';
    memcpy(cmd + 2, tail, n);
    cmd[n + 2] = '\r';
    chk(uc_mem_write(uc, BASE + 0x80, cmd, n + 3));
    if (bios)
        chk(uc_mem_write(uc, 0x100000 - biossize, bios, biossize));
    setreg(uc, UC_X86_REG_CS, SEG);
    setreg(uc, UC_X86_REG_DS, SEG);
    setreg(uc, UC_X86_REG_ES, SEG);
    setreg(uc, UC_X86_REG_SS, SEG);
    setreg(uc, UC_X86_REG_SP, 0xFFFE);
    chk(uc_hook_add(uc, &h1, UC_HOOK_INTR, on_intr, r, 1, 0));
    chk(uc_hook_add(uc, &h2, UC_HOOK_INSN, on_in, r, 1, 0, UC_X86_INS_IN));
    chk(uc_hook_add(uc, &h3, UC_HOOK_INSN, on_out, r, 1, 0, UC_X86_INS_OUT));
    chk(uc_emu_start(uc, BASE + 0x100, BASE + 0xFFFF, 0, 200000000));
    uc_close(uc);
}

static long load(char const* dir, char const* name, uint8_t* buf, long max)
{
    char* path = (char*)malloc(strlen(dir) + strlen(name) + 2);
    FILE* fp;
    long n;

    if (!path)
        die("no memory");
    strcpy(path, dir);
    if (*dir)
        strcat(path, "/");
    strcat(path, name);
    fp = fopen(path, "rb");
    if (!fp)
        die("cannot open %s", path);
    n = (long)fread(buf, 1, max, fp);
    fclose(fp);
    free(path);
    return n;
}

static void fill(uint8_t* p, long n)
{
    while (n-- > 0) {
        s_rnd = s_rnd * 1103515245UL + 12345UL;
        *p++ = (uint8_t)(s_rnd >> 16);
    }
}

static int same(Run const* r, uint8_t const* p, long n)
{
    return r->size == n && memcmp(r->data, p, n) == 0;
}

static char const* exitstr(Run const* r)
{
    static char s_buf[16];

    if (r->exit_code < 0)
        return "None";
    sprintf(s_buf, "%d", r->exit_code);
    return s_buf;
}

static char const* tf(int f)
{
    return f ? "True" : "False";
}

static char const* okfail(int f)
{
    return f ? "OK" : "FAIL";
}

int main(int argc, char** argv)
{
    static uint8_t s_savesub[COM_MAX], s_savebios[COM_MAX], s_sub[0x10000], s_bios[4096], s_big[8192];
    static Run s_run;
    Run* r = &s_run;
    long nsub, nbios, subsize;
    int ok = 1, good;

    if (argc < 2) {
        fprintf(stderr, "usage: test_dos DIR [SUBSYS11.ROM]\n");
        return 1;
    }
    nsub = load(argv[1], "SAVESUB.COM", s_savesub, COM_MAX);
    nbios = load(argv[1], "SAVEBIOS.COM", s_savebios, COM_MAX);
    if (argc > 2) {
        subsize = load("", argv[2], s_sub, sizeof s_sub);
    } else {
        subsize = SUB_SIZE;
        fill(s_sub, subsize);
    }
    fill(s_bios, sizeof s_bios);

    run(r, s_savesub, nsub, "MYSUB.ROM", s_sub, subsize, NULL, 0);
    good = r->exit_code == 0 && strcmp(r->name, "MYSUB.ROM") == 0 && same(r, s_sub, subsize) && r->io.copies == 320;
    printf("SAVESUB  exit=%s name=%s bytes=%ld copies=%d identical=%s %s\n", exitstr(r), r->name, r->size,
           r->io.copies, tf(same(r, s_sub, subsize)), okfail(good));
    ok &= good;

    run(r, s_savesub, nsub, "", s_sub, subsize, NULL, 0);
    good = strcmp(r->name, "SUBSYS11.ROM") == 0 && same(r, s_sub, subsize);
    printf("SAVESUB  default name %s %s\n", r->name, okfail(good));
    ok &= good;

    run(r, s_savebios, nbios, "B.ROM", s_sub, subsize, s_bios, sizeof s_bios);
    good = r->exit_code == 0 && strcmp(r->name, "B.ROM") == 0 && same(r, s_bios, sizeof s_bios);
    printf("SAVEBIOS exit=%s name=%s bytes=%ld identical=%s %s\n", exitstr(r), r->name, r->size,
           tf(same(r, s_bios, sizeof s_bios)), okfail(good));
    ok &= good;

    run(r, s_savebios, nbios, "", s_sub, subsize, s_bios, sizeof s_bios);
    good = strcmp(r->name, "BIOS86.ROM") == 0 && same(r, s_bios, sizeof s_bios);
    printf("SAVEBIOS default name %s %s\n", r->name, okfail(good));
    ok &= good;

    fill(s_big, sizeof s_big);
    run(r, s_savebios, nbios, "B8.ROM 8", s_sub, subsize, s_big, sizeof s_big);
    good = same(r, s_big, sizeof s_big);
    printf("SAVEBIOS 8 KB: %ld bytes %s\n", r->size, okfail(good));
    ok &= good;
    return ok ? 0 : 1;
}
