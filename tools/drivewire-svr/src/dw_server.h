// dw_server.h: DriveWire server, one guest on one link
// SPDX-License-Identifier: Zlib
#pragma once

#include "dw_defs.h"
#include "dw_disk.h"
#include "dw_vser.h"
#include "link.h"

#include <array>
#include <csignal>
#include <cstdint>
#include <vector>

class DwServer {
public:
    explicit DwServer(Link& link);
    ~DwServer();

    void     set_gap_ms(int ms) { gap_ms_ = ms; }
    void     set_print_path(char const* path) { prt_path_ = path; }
    void     set_listen_addr(char const* addr) { vser_.set_listen_addr(addr); }
    DwDrive& drive(int n) { return drives_[(size_t)n]; }
    void     run(volatile std::sig_atomic_t const* stop);

private:
    bool     recv(uint8_t* p, int n);
    bool     send(uint8_t const* p, int n);
    uint32_t lsn_of(uint8_t const* p) const { return ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3]; }
    void     dispatch(uint8_t op);
    void     op_read(uint8_t op);
    void     op_readex(uint8_t op);
    void     op_write(uint8_t op);
    void     op_time();
    void     op_stat(uint8_t op);
    void     op_dwinit();
    void     op_print();
    void     op_print_flush();
    void     op_nameobj(uint8_t op);
    void     op_reset();
    void     op_serread();
    void     op_serreadm();
    void     op_serwrite(uint8_t op);
    void     op_serwritem();
    void     op_serstat(uint8_t op);
    void     op_serchan(uint8_t op);
    void     op_unknown(uint8_t op);

    Link&                                 link_;
    int                                   gap_ms_;
    char const*                           prt_path_;
    bool                                  lost_;
    std::array<DwDrive, dw::DRIVE_COUNT>  drives_;
    DwVSer                                vser_;
    std::array<uint8_t, 4 + dw::SECTOR_SIZE + 2> pkt_;
    std::array<uint8_t, 3 + dw::SECTOR_SIZE>     out_;
    std::vector<uint8_t>                  prt_;
    uint32_t                              reads_;
    uint32_t                              writes_;
    uint32_t                              errors_;
};
