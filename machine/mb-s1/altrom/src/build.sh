#!/bin/sh
# S1IPL.TXT / L3IPL.TXT -> bin/S1BAS2.ROM (32K) / bin/L3BAS.ROM (24K) with as63
set -e
here=$(cd "$(dirname "$0")" && pwd)
root=$here/..
AS=${AS:-as63}
O=$root/bin; B=$root/build; mkdir -p $O $B
$AS -8 -l=$B/S1IPL.lst -o=$B/S1IPL.bin $here/S1IPL.TXT | tail -1
$AS -8 -l=$B/L3IPL.lst -o=$O/L3BAS.ROM $here/L3IPL.TXT | tail -1
test $(wc -c < $B/S1IPL.bin) -eq 4096
test $(wc -c < $O/L3BAS.ROM) -eq 24576
{ head -c 28672 /dev/zero | tr '\0' '\377'; cat $B/S1IPL.bin; } > $O/S1BAS2.ROM
