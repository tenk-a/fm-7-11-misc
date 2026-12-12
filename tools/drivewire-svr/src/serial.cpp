// serial.cpp: serial port link (Win32 COM / POSIX tty)
// SPDX-License-Identifier: BSL-1.0
#include "serial.h"

#include <cstdio>
#include <cstring>

#ifdef _WIN32
#include <windows.h>

SerialLink::SerialLink() : h_(INVALID_HANDLE_VALUE), to_ms_(-2) { err_[0] = '\0'; }

SerialLink::~SerialLink() { close(); }

bool SerialLink::open(char const* name, int baud)
{
    char path[64];
    std::snprintf(path, sizeof path, "\\\\.\\%s", name);
    HANDLE h = CreateFileA(path, GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
    if (h == INVALID_HANDLE_VALUE) {
        DWORD e = GetLastError();
        if (e == ERROR_ACCESS_DENIED || e == ERROR_SHARING_VIOLATION)
            std::snprintf(err_, sizeof err_, "in use by another program");
        else if (e == ERROR_FILE_NOT_FOUND || e == ERROR_PATH_NOT_FOUND)
            std::snprintf(err_, sizeof err_, "no such port");
        else
            std::snprintf(err_, sizeof err_, "error %lu", (unsigned long)e);
        return false;
    }
    DCB dcb;
    std::memset(&dcb, 0, sizeof dcb);
    dcb.DCBlength = sizeof dcb;
    GetCommState(h, &dcb);
    dcb.BaudRate     = (DWORD)baud;
    dcb.ByteSize     = 8;
    dcb.Parity       = NOPARITY;
    dcb.StopBits     = ONESTOPBIT;
    dcb.fBinary      = TRUE;
    dcb.fParity      = FALSE;
    dcb.fOutxCtsFlow = FALSE;
    dcb.fOutxDsrFlow = FALSE;
    dcb.fDsrSensitivity = FALSE;
    dcb.fOutX        = FALSE;
    dcb.fInX         = FALSE;
    dcb.fNull        = FALSE;
    dcb.fAbortOnError = FALSE;
    dcb.fDtrControl  = DTR_CONTROL_ENABLE;
    dcb.fRtsControl  = RTS_CONTROL_ENABLE;
    if (!SetCommState(h, &dcb)) {
        std::snprintf(err_, sizeof err_, "cannot set %d 8N1 (error %lu)", baud, (unsigned long)GetLastError());
        CloseHandle(h);
        return false;
    }
    PurgeComm(h, PURGE_RXCLEAR | PURGE_TXCLEAR);
    h_     = h;
    to_ms_ = -2;
    return true;
}

bool SerialLink::ready(int) { return h_ != INVALID_HANDLE_VALUE; }

int SerialLink::read(uint8_t* buf, int len, int timeout_ms)
{
    if (h_ == INVALID_HANDLE_VALUE)
        return -1;
    if (timeout_ms != to_ms_) {
        COMMTIMEOUTS to;
        std::memset(&to, 0, sizeof to);
        to.ReadIntervalTimeout        = MAXDWORD;
        to.ReadTotalTimeoutMultiplier = MAXDWORD;
        to.ReadTotalTimeoutConstant   = timeout_ms < 0 ? MAXDWORD - 1 : (DWORD)(timeout_ms > 0 ? timeout_ms : 1);
        SetCommTimeouts((HANDLE)h_, &to);
        to_ms_ = timeout_ms;
    }
    DWORD got = 0;
    if (!ReadFile((HANDLE)h_, buf, (DWORD)len, &got, nullptr))
        return -1;
    return (int)got;
}

bool SerialLink::write(uint8_t const* buf, int len)
{
    while (len > 0) {
        DWORD put = 0;
        if (!WriteFile((HANDLE)h_, buf, (DWORD)len, &put, nullptr))
            return false;
        buf += put;
        len -= (int)put;
    }
    return true;
}

void SerialLink::drop() {}

void SerialLink::close()
{
    if (h_ != INVALID_HANDLE_VALUE)
        CloseHandle((HANDLE)h_);
    h_ = INVALID_HANDLE_VALUE;
}

#else
#include <fcntl.h>
#include <poll.h>
#include <termios.h>
#include <unistd.h>
#include <cerrno>

static speed_t baud_code(int baud)
{
    switch (baud) {
    case 1200:   return B1200;
    case 2400:   return B2400;
    case 4800:   return B4800;
    case 9600:   return B9600;
    case 19200:  return B19200;
    case 38400:  return B38400;
    case 57600:  return B57600;
    case 115200: return B115200;
    case 230400: return B230400;
    default:
        break;
    }
    return 0;
}

SerialLink::SerialLink() : fd_(-1) { err_[0] = '\0'; }

SerialLink::~SerialLink() { close(); }

bool SerialLink::open(char const* name, int baud)
{
    speed_t sp = baud_code(baud);
    if (sp == 0) {
        std::snprintf(err_, sizeof err_, "unsupported speed");
        return false;
    }
    int fd = ::open(name, O_RDWR | O_NOCTTY);
    if (fd < 0) {
        std::snprintf(err_, sizeof err_, "%s", std::strerror(errno));
        return false;
    }
    struct termios t;
    if (tcgetattr(fd, &t) != 0) {
        std::snprintf(err_, sizeof err_, "%s", std::strerror(errno));
        ::close(fd);
        return false;
    }
    cfmakeraw(&t);
    t.c_cflag &= ~(CSTOPB | PARENB | CRTSCTS);
    t.c_cflag |= CS8 | CLOCAL | CREAD;
    t.c_cc[VMIN]  = 0;
    t.c_cc[VTIME] = 0;
    cfsetispeed(&t, sp);
    cfsetospeed(&t, sp);
    if (tcsetattr(fd, TCSANOW, &t) != 0) {
        std::snprintf(err_, sizeof err_, "%s", std::strerror(errno));
        ::close(fd);
        return false;
    }
    tcflush(fd, TCIOFLUSH);
    fd_ = fd;
    return true;
}

bool SerialLink::ready(int) { return fd_ >= 0; }

int SerialLink::read(uint8_t* buf, int len, int timeout_ms)
{
    if (fd_ < 0)
        return -1;
    struct pollfd p;
    p.fd     = fd_;
    p.events = POLLIN;
    int r = poll(&p, 1, timeout_ms);
    if (r < 0)
        return errno == EINTR ? 0 : -1;
    if (r == 0)
        return 0;
    ssize_t n = ::read(fd_, buf, (size_t)len);
    if (n < 0)
        return (errno == EINTR || errno == EAGAIN) ? 0 : -1;
    return (int)n;
}

bool SerialLink::write(uint8_t const* buf, int len)
{
    while (len > 0) {
        ssize_t n = ::write(fd_, buf, (size_t)len);
        if (n < 0) {
            if (errno == EINTR || errno == EAGAIN)
                continue;
            return false;
        }
        buf += n;
        len -= (int)n;
    }
    return true;
}

void SerialLink::drop() {}

void SerialLink::close()
{
    if (fd_ >= 0)
        ::close(fd_);
    fd_ = -1;
}

#endif
