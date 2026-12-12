// dw_server.cpp: DriveWire transactions (disk, time, print, virtual serial) on one link
// SPDX-License-Identifier: Zlib
#include "dw_server.h"
#include "log.h"

#include <cstdio>
#include <cstring>
#include <ctime>

using namespace dw;

static constexpr size_t PRINT_BUF = 4096;

static char const* op_name(uint8_t op)
{
    switch (op) {
    case OP_READ:     return "READ";
    case OP_REREAD:   return "REREAD";
    case OP_READEX:   return "READEX";
    case OP_REREADEX: return "REREADEX";
    case OP_WRITE:    return "WRITE";
    case OP_REWRITE:  return "REWRITE";
    case OP_GETSTAT:  return "GETSTAT";
    case OP_SETSTAT:  return "SETSTAT";
    case OP_NAMEOBJ_MOUNT:  return "NAMEOBJ_MOUNT";
    case OP_NAMEOBJ_CREATE: return "NAMEOBJ_CREATE";
    default:
        break;
    }
    return "?";
}

DwServer::DwServer(Link& link)
    : link_(link), gap_ms_(500), prt_path_("drivewire.prt"), lost_(false), vser_(drives_), reads_(0), writes_(0), errors_(0)
{
    prt_.reserve(PRINT_BUF);
}

DwServer::~DwServer()
{
    op_print_flush();
}

bool DwServer::recv(uint8_t* p, int n)
{
    int r = link_.read_full(p, n, gap_ms_);
    if (r < 0) {
        lost_ = true;
        return false;
    }
    if (r > 0)
        log_hex(3, "rx", p, r);
    if (r != n) {
        log_printf(1, "timeout: %d of %d byte(s)", r, n);
        return false;
    }
    return true;
}

bool DwServer::send(uint8_t const* p, int n)
{
    log_hex(3, "tx", p, n);
    if (!link_.write(p, n)) {
        lost_ = true;
        return false;
    }
    return true;
}

void DwServer::run(volatile std::sig_atomic_t const* stop)
{
    bool up = false;
    while (!*stop) {
        if (!link_.ready(500))
            continue;
        if (!up) {
            log_printf(1, "link up");
            up = true;
        }
        uint8_t op = 0;
        int r = link_.read(&op, 1, vser_.tx_pending() ? 10 : 500);
        if (r > 0) {
            log_hex(3, "op", &op, 1);
            lost_ = false;
            dispatch(op);
        } else if (r == 0) {
            vser_.flush();
        }
        if (r < 0 || lost_) {
            link_.drop();
            vser_.reset();
            log_printf(1, "link down (read %u, write %u, error %u)", reads_, writes_, errors_);
            up    = false;
            lost_ = false;
        }
    }
    vser_.reset();
    for (auto& d : drives_)
        d.flush();
    op_print_flush();
}

void DwServer::dispatch(uint8_t op)
{
    switch (op) {
    case OP_NOP:
        break;
    case OP_RESET1:
    case OP_RESET2:
    case OP_RESET3:
        op_reset();
        break;
    case OP_INIT:
        log_printf(1, "INIT");
        break;
    case OP_TERM:
        log_printf(1, "TERM");
        break;
    case OP_READ:
    case OP_REREAD:
        op_read(op);
        break;
    case OP_READEX:
    case OP_REREADEX:
        op_readex(op);
        break;
    case OP_WRITE:
    case OP_REWRITE:
        op_write(op);
        break;
    case OP_GETSTAT:
    case OP_SETSTAT:
        op_stat(op);
        break;
    case OP_TIME:
        op_time();
        break;
    case OP_PRINT:
        op_print();
        break;
    case OP_PRINTFLUSH:
        op_print_flush();
        break;
    case OP_DWINIT:
        op_dwinit();
        break;
    case OP_NAMEOBJ_MOUNT:
    case OP_NAMEOBJ_CREATE:
        op_nameobj(op);
        break;
    case OP_SERREAD:
        op_serread();
        break;
    case OP_SERREADM:
        op_serreadm();
        break;
    case OP_SERWRITE:
        op_serwrite(op);
        break;
    case OP_SERWRITEM:
        op_serwritem();
        break;
    case OP_SERGETSTAT:
    case OP_SERSETSTAT:
        op_serstat(op);
        break;
    case OP_SERINIT:
    case OP_SERTERM:
        op_serchan(op);
        break;
    case OP_230K230K:
    case OP_230K115K:
        break;
    default:
        if ((op & 0xF0) == OP_FASTWRITE)
            op_serwrite(op);
        else
            op_unknown(op);
        break;
    }
}

void DwServer::op_reset()
{
    for (auto& d : drives_)
        d.flush();
    vser_.reset();
    log_printf(1, "RESET");
}

void DwServer::op_serread()
{
    uint8_t r[2];
    vser_.pump();
    vser_.poll(r);
    if (r[0] != 0)
        log_printf(3, "SERREAD %02X %02X", r[0], r[1]);
    send(r, 2);
}

void DwServer::op_serreadm()
{
    uint8_t b[2];
    if (!recv(b, 2) || b[1] == 0)
        return;
    if (!vser_.take(b[0], out_.data(), b[1])) {
        ++errors_;
        log_printf(1, "SERREADM N%u %u: not so many bytes waiting (no reply)", b[0], b[1]);
        return;
    }
    send(out_.data(), b[1]);
}

void DwServer::op_serwrite(uint8_t op)
{
    uint8_t b[2];
    if (op == OP_SERWRITE) {
        if (!recv(b, 2))
            return;
    } else {
        b[0] = (uint8_t)(op - OP_FASTWRITE);
        if (!recv(b + 1, 1))
            return;
    }
    vser_.put(b[0], b[1]);
}

void DwServer::op_serwritem()
{
    uint8_t b[2];
    if (!recv(b, 2) || !recv(pkt_.data(), b[1]))
        return;
    for (int i = 0; i < b[1]; ++i)
        vser_.put(b[0], pkt_[(size_t)i]);
}

void DwServer::op_serstat(uint8_t op)
{
    static constexpr uint8_t SS_COMST = 0x28;
    static constexpr uint8_t SS_OPEN  = 0x29;
    static constexpr uint8_t SS_CLOSE = 0x2A;
    uint8_t b[2];
    if (!recv(b, 2))
        return;
    log_printf(2, "%s N%u code %02X", op == OP_SERGETSTAT ? "SERGETSTAT" : "SERSETSTAT", b[0], b[1]);
    if (op == OP_SERGETSTAT)
        return;
    if (b[1] == SS_COMST)
        recv(pkt_.data(), 26);
    else if (b[1] == SS_OPEN)
        vser_.open(b[0]);
    else if (b[1] == SS_CLOSE)
        vser_.close(b[0]);
}

void DwServer::op_serchan(uint8_t op)
{
    uint8_t ch;
    if (!recv(&ch, 1))
        return;
    if (op == OP_SERINIT)
        vser_.open(ch);
    else
        vser_.close(ch);
}

void DwServer::op_read(uint8_t op)
{
    if (!recv(pkt_.data(), 4))
        return;
    uint8_t  d   = pkt_[0];
    uint32_t lsn = lsn_of(pkt_.data());
    uint8_t  e   = drives_[d].read(lsn, out_.data() + 3);
    ++reads_;
    if (e != E_OK) {
        ++errors_;
        log_printf(1, "%s d%u %06X error %02X", op_name(op), d, lsn, e);
        send(&e, 1);
        return;
    }
    uint16_t s = checksum(out_.data() + 3, SECTOR_SIZE);
    out_[0] = E_OK;
    out_[1] = (uint8_t)(s >> 8);
    out_[2] = (uint8_t)s;
    log_printf(2, "%s d%u %06X", op_name(op), d, lsn);
    send(out_.data(), 3 + SECTOR_SIZE);
}

void DwServer::op_readex(uint8_t op)
{
    if (!recv(pkt_.data(), 4))
        return;
    uint8_t  d   = pkt_[0];
    uint32_t lsn = lsn_of(pkt_.data());
    uint8_t  e   = drives_[d].read(lsn, out_.data());
    ++reads_;
    if (e != E_OK)
        std::memset(out_.data(), 0, SECTOR_SIZE);
    if (!send(out_.data(), SECTOR_SIZE))
        return;
    uint8_t g[2];
    if (!recv(g, 2))
        return;
    if (e == E_OK) {
        uint16_t s = checksum(out_.data(), SECTOR_SIZE);
        if (s != (uint16_t)((g[0] << 8) | g[1]))
            e = E_CRC;
    }
    if (e != E_OK) {
        ++errors_;
        log_printf(1, "%s d%u %06X error %02X", op_name(op), d, lsn, e);
    } else {
        log_printf(2, "%s d%u %06X", op_name(op), d, lsn);
    }
    send(&e, 1);
}

void DwServer::op_write(uint8_t op)
{
    if (!recv(pkt_.data(), 4 + SECTOR_SIZE + 2))
        return;
    uint8_t  d   = pkt_[0];
    uint32_t lsn = lsn_of(pkt_.data());
    uint16_t s   = checksum(pkt_.data() + 4, SECTOR_SIZE);
    uint16_t g   = (uint16_t)((pkt_[4 + SECTOR_SIZE] << 8) | pkt_[4 + SECTOR_SIZE + 1]);
    uint8_t  e   = s != g ? (uint8_t)E_CRC : drives_[d].write(lsn, pkt_.data() + 4);
    ++writes_;
    if (e != E_OK) {
        ++errors_;
        log_printf(1, "%s d%u %06X error %02X", op_name(op), d, lsn, e);
    } else {
        log_printf(2, "%s d%u %06X", op_name(op), d, lsn);
    }
    send(&e, 1);
}

void DwServer::op_time()
{
    std::time_t t  = std::time(nullptr);
    std::tm     tm = *std::localtime(&t);
    uint8_t     b[6];
    b[0] = (uint8_t)tm.tm_year;
    b[1] = (uint8_t)(tm.tm_mon + 1);
    b[2] = (uint8_t)tm.tm_mday;
    b[3] = (uint8_t)tm.tm_hour;
    b[4] = (uint8_t)tm.tm_min;
    b[5] = (uint8_t)tm.tm_sec;
    log_printf(1, "TIME %04d-%02d-%02d %02d:%02d:%02d", tm.tm_year + 1900, b[1], b[2], b[3], b[4], b[5]);
    send(b, 6);
}

void DwServer::op_stat(uint8_t op)
{
    uint8_t b[2];
    if (recv(b, 2))
        log_printf(2, "%s d%u code %02X", op_name(op), b[0], b[1]);
}

void DwServer::op_dwinit()
{
    static constexpr uint8_t VERSION = 4;
    uint8_t b;
    if (!recv(&b, 1))
        return;
    log_printf(1, "DWINIT %02X", b);
    send(&VERSION, 1);
}

void DwServer::op_print()
{
    uint8_t b;
    if (!recv(&b, 1))
        return;
    if (prt_.size() >= PRINT_BUF)
        op_print_flush();
    prt_.push_back(b);
}

void DwServer::op_print_flush()
{
    if (prt_.empty() || prt_path_ == nullptr)
        return;
    FILE* fp = std::fopen(prt_path_, "ab");
    if (fp != nullptr) {
        std::fwrite(prt_.data(), 1, prt_.size(), fp);
        std::fclose(fp);
    } else {
        log_printf(0, "cannot write %s", prt_path_);
    }
    log_printf(1, "PRINTFLUSH %u byte(s)", (unsigned)prt_.size());
    prt_.clear();
}

void DwServer::op_nameobj(uint8_t op)
{
    uint8_t n;
    if (!recv(&n, 1) || !recv(pkt_.data(), n))
        return;
    log_printf(1, "%s %.*s: not supported", op_name(op), (int)n, (char const*)pkt_.data());
    uint8_t r = 0;
    send(&r, 1);
}

void DwServer::op_unknown(uint8_t op)
{
    log_printf(1, "op %02X ignored", op);
}
