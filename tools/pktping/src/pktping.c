// pktping: ARP + ICMP echo over a packet driver (MS-DOS, not machine specific)
// usage: pktping MY_IP TARGET_IP [seconds] [packet_int_hex]
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dos.h>
#include <i86.h>

typedef unsigned char  u8;
typedef unsigned short u16;
typedef unsigned long  u32;

u8  g_rx_buf[1600];
u16 g_rx_len;
u16 volatile g_rx_full;
extern void far rx_stub(void);

static int  s_int = 0x60;
static u8   s_mac[6], s_tmac[6], s_ip[4], s_tip[4];
static int  s_have_tmac;
static u8   s_tx[128];
static u16  s_seq;
static int  s_sent, s_got, s_answered, s_arp_in;

static u16 csum(u8 const* p, int n)
{
    u32 s = 0;
    for (; n > 1; n -= 2, p += 2) s += ((u16)p[0] << 8) | p[1];
    if (n) s += (u16)p[0] << 8;
    while (s >> 16) s = (s & 0xFFFF) + (s >> 16);
    return (u16)~s;
}

static int pkt_access(u16 type)
{
    union REGS r;
    struct SREGS s;
    static u8 t[2];
    t[0] = (u8)(type >> 8); t[1] = (u8)type;
    segread(&s);
    r.h.ah = 2; r.h.al = 1; r.x.bx = 0xFFFF; r.h.dl = 0; r.x.cx = 2;
    r.x.si = FP_OFF(t);
    s.es = FP_SEG(rx_stub); r.x.di = FP_OFF(rx_stub);
    int86x(s_int, &r, &r, &s);
    if (r.x.cflag) { printf("access_type %04x failed: error %d\n", type, r.h.dh); return -1; }
    return (int)r.x.ax;
}

static void pkt_release(int h)
{
    union REGS r;
    r.h.ah = 3; r.x.bx = (u16)h;
    int86(s_int, &r, &r);
}

static int pkt_send(u8 *p, int n)
{
    union REGS r;
    struct SREGS s;
    if (n < 60) { memset(p + n, 0, 60 - n); n = 60; }
    segread(&s);
    r.h.ah = 4; r.x.cx = (u16)n; r.x.si = FP_OFF(p);
    int86x(s_int, &r, &r, &s);
    return r.x.cflag ? -1 : 0;
}

static int pkt_addr(int h)
{
    union REGS r;
    struct SREGS s;
    segread(&s);
    s.es = s.ds;
    r.h.ah = 6; r.x.bx = (u16)h; r.x.cx = 6; r.x.di = FP_OFF(s_mac);
    int86x(s_int, &r, &r, &s);
    return r.x.cflag ? -1 : 0;
}

static int has_driver(void)
{
    u8 far* v = (u8 far*)_dos_getvect(s_int);
    return v && _fmemcmp(v + 3, "PKT DRVR", 8) == 0;
}

static u32 ticks(void)
{
    struct dostime_t t;
    _dos_gettime(&t);
    return ((u32)t.hour * 3600UL + (u32)t.minute * 60UL + t.second) * 100UL + t.hsecond;
}

static void parse_ip(char const* s, u8 *ip)
{
    int a = 0, b = 0, c = 0, d = 0;
    sscanf(s, "%d.%d.%d.%d", &a, &b, &c, &d);
    ip[0] = (u8)a; ip[1] = (u8)b; ip[2] = (u8)c; ip[3] = (u8)d;
}

static void arp_send(int op, u8 const* dmac, u8 const* tmac, u8 const* tip)
{
    u8 *p = s_tx;
    memcpy(p, dmac, 6); memcpy(p + 6, s_mac, 6); p[12] = 0x08; p[13] = 0x06;
    p[14] = 0; p[15] = 1; p[16] = 8; p[17] = 0; p[18] = 6; p[19] = 4; p[20] = 0; p[21] = (u8)op;
    memcpy(p + 22, s_mac, 6); memcpy(p + 28, s_ip, 4);
    memcpy(p + 32, tmac, 6); memcpy(p + 38, tip, 4);
    pkt_send(p, 42);
}

static void echo_send(void)
{
    u8 *p = s_tx, *ip = p + 14, *ic = p + 34;
    u16 c;
    int i;
    memcpy(p, s_tmac, 6); memcpy(p + 6, s_mac, 6); p[12] = 0x08; p[13] = 0x00;
    memset(ip, 0, 20);
    ip[0] = 0x45; ip[3] = 20 + 8 + 32; ip[5] = (u8)++s_seq; ip[8] = 64; ip[9] = 1;
    memcpy(ip + 12, s_ip, 4); memcpy(ip + 16, s_tip, 4);
    c = csum(ip, 20); ip[10] = (u8)(c >> 8); ip[11] = (u8)c;
    ic[0] = 8; ic[1] = 0; ic[2] = 0; ic[3] = 0; ic[4] = 0x98; ic[5] = 0x01; ic[6] = 0; ic[7] = (u8)s_seq;
    for (i = 0; i < 32; ++i) ic[8 + i] = (u8)('a' + i % 23);
    c = csum(ic, 40); ic[2] = (u8)(c >> 8); ic[3] = (u8)c;
    pkt_send(p, 14 + 20 + 40);
    ++s_sent;
}

static void on_packet(u8 *p, int n)
{
    if (n < 42) return;
    if (p[12] == 0x08 && p[13] == 0x06) {
        if (memcmp(p + 38, s_ip, 4) != 0) return;
        if (p[21] == 1) {
            ++s_arp_in;
            arp_send(2, p + 22, p + 22, p + 28);
        } else if (p[21] == 2 && memcmp(p + 28, s_tip, 4) == 0 && !s_have_tmac) {
            memcpy(s_tmac, p + 22, 6);
            s_have_tmac = 1;
            printf("ARP reply: %d.%d.%d.%d is at %02x:%02x:%02x:%02x:%02x:%02x\n", s_tip[0], s_tip[1], s_tip[2], s_tip[3],
                   s_tmac[0], s_tmac[1], s_tmac[2], s_tmac[3], s_tmac[4], s_tmac[5]);
        }
    } else if (p[12] == 0x08 && p[13] == 0x00) {
        u8 *ip = p + 14;
        int hl = (ip[0] & 15) * 4, tl = (ip[2] << 8) | ip[3];
        u8 *ic = ip + hl;
        if (ip[9] != 1 || memcmp(ip + 16, s_ip, 4) != 0 || 14 + tl > n) return;
        if (ic[0] == 0) {
            ++s_got;
            printf("echo reply from %d.%d.%d.%d seq %d\n", ip[12], ip[13], ip[14], ip[15], ic[7]);
        } else if (ic[0] == 8 && tl <= 100) {
            u16 c;
            memcpy(s_tx, p, 14 + tl);
            memcpy(s_tx, p + 6, 6); memcpy(s_tx + 6, s_mac, 6);
            memcpy(s_tx + 14 + 12, ip + 16, 4); memcpy(s_tx + 14 + 16, ip + 12, 4);
            s_tx[14 + hl] = 0; s_tx[14 + hl + 2] = 0; s_tx[14 + hl + 3] = 0;
            c = csum(s_tx + 14 + hl, tl - hl);
            s_tx[14 + hl + 2] = (u8)(c >> 8); s_tx[14 + hl + 3] = (u8)c;
            pkt_send(s_tx, 14 + tl);
            ++s_answered;
        }
    }
}

int main(int argc, char **argv)
{
    static u8 const bc[6] = {0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF};
    static u8 const z6[6] = {0, 0, 0, 0, 0, 0};
    int h_arp, h_ip, secs = 20;
    u32 t0, tn, now;
    if (argc < 3) { printf("usage: pktping MY_IP TARGET_IP [seconds] [packet_int_hex]\n"); return 1; }
    parse_ip(argv[1], s_ip);
    parse_ip(argv[2], s_tip);
    if (argc > 3) secs = atoi(argv[3]);
    if (argc > 4) s_int = (int)strtol(argv[4], 0, 16);
    if (!has_driver()) { printf("no packet driver at int %02x\n", s_int); return 1; }
    h_arp = pkt_access(0x0806);
    if (h_arp < 0) return 1;
    h_ip = pkt_access(0x0800);
    if (h_ip < 0) { pkt_release(h_arp); return 1; }
    if (pkt_addr(h_arp)) printf("get_address failed\n");
    printf("my address %02x:%02x:%02x:%02x:%02x:%02x, %d.%d.%d.%d\n", s_mac[0], s_mac[1], s_mac[2], s_mac[3], s_mac[4], s_mac[5],
           s_ip[0], s_ip[1], s_ip[2], s_ip[3]);
    t0 = ticks();
    tn = t0;
    for (;;) {
        now = ticks();
        if (now < t0) t0 = now;
        if (now - t0 > (u32)secs * 100UL) break;
        if (now >= tn) {
            tn = now + 100;
            if (!s_have_tmac) arp_send(1, bc, z6, s_tip);
            else if (s_sent < 4) echo_send();
        }
        if (g_rx_full) {
            on_packet(g_rx_buf, (int)g_rx_len);
            g_rx_full = 0;
        }
    }
    pkt_release(h_ip);
    pkt_release(h_arp);
    printf("ARP reply %s, echo sent %d, replies %d, ARP requests answered %d, echo requests answered %d\n",
           s_have_tmac ? "yes" : "NO", s_sent, s_got, s_arp_in, s_answered);
    return 0;
}
