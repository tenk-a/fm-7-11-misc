* ls: list directory contents

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
NAMESZ              set       3072
MAXENT              set       160

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
                    use       lib/dirvar.asm
o.a                 rmb       1
o.uA                rmb       1
o.d                 rmb       1
o.F                 rmb       1
o.i                 rmb       1
o.l                 rmb       1
o.1                 rmb       1
o.r                 rmb       1
status              rmb       1
needfd              rmb       1
cols                rmb       1
termw               rmb       1
colw                rmb       1
rows                rmb       1
nent                rmb       1
dpath               rmb       1
nextnm              rmb       2
ops                 rmb       2
nops                rmb       1
now                 rmb       6
row                 rmb       1
col                 rmb       1
wr                  rmb       1
lsn4                rmb       4
shown               rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
dent                rmb       DE.SZ
fd                  rmb       16
optbuf              rmb       32
ents                rmb       2*MAXENT
names               rmb       NAMESZ
                    rmb       250
size                equ       .

name                fcs       /ls/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm
                    use       lib/dir.asm
                    use       lib/getfdi.asm

opttab              fcb       'a,o.a
                    fcb       'A,o.uA
                    fcb       'd,o.d
                    fcb       'F,o.F
                    fcb       'i,o.i
                    fcb       'l,o.l
                    fcb       '1,o.1
                    fcb       'r,o.r
                    fcb       0
dot                 fcn       "."

main                leay      opttab,pcr
                    lbsr      options
                    bcc       main1
                    ldb       #EXIT_FAIL
                    rts
main1               stx       <ops
                    lda       <argc
                    sta       <nops
                    lda       <o.l
                    ora       <o.F
                    sta       <needfd
                    leax      now,u
                    os9       F$Time
                    lda       #80
                    sta       <termw
                    lda       <o.l
                    ora       <o.1
                    bne       main2
                    lda       #STDOUT
                    ldb       #SS.Opt
                    leax      optbuf,u
                    os9       I$GetStt
                    bcs       main2
                    lda       ,x
                    cmpa      #DT.SCF
                    bne       main2
                    inc       <cols
                    lda       #STDOUT
                    ldb       #SS.ScSiz
                    os9       I$GetStt
                    bcs       main2
                    tfr       x,d
                    tsta
                    bne       main2
                    stb       <termw
main2               ldy       <ops
                    tst       <nops
                    bne       main3
                    leax      dot,pcr
                    bsr       lsarg
                    bra       main9
main3               ldx       ,y++
                    beq       main9
                    bsr       lsarg
                    bra       main3
main9               ldb       <status
                    rts

lsarg               pshs      x,y
                    leay      pathbuf,u
                    lbsr      fixpath
                    tst       <o.d
                    bne       lsa.file
                    pshs      x
                    lda       #DIR.+READ.
                    os9       I$Open
                    puls      x
                    bcs       lsa.file
                    sta       <dpath
                    lda       <nops
                    cmpa      #2
                    blo       lsa1
                    tst       <shown
                    beq       lsa0
                    lbsr      putnl
lsa0                ldx       ,s
                    lbsr      puts
                    lda       #':
                    lbsr      putc
                    lbsr      putnl
lsa1                bsr       lsdir
                    lda       <dpath
                    os9       I$Close
                    bra       lsa8
lsa.file            pshs      x
                    lda       #READ.
                    os9       I$Open
                    puls      x
                    bcc       lsa.f0
                    lda       #DIR.+READ.
                    os9       I$Open
                    bcs       lsa.err
lsa.f0
                    pshs      a
                    ldb       #SS.FD
                    leax      fd,u
                    ldy       #16
                    os9       I$GetStt
                    puls      a
                    pshs      cc,b
                    os9       I$Close
                    puls      cc,b
                    bcs       lsa.err
                    lda       #$FF
                    sta       <dpath
                    clr       <nent
                    ldx       ,s
                    leay      names,u
                    sty       ents,u
                    clr       ,y+
                    clr       ,y+
                    clr       ,y+
lsa.f1              lda       ,x+
                    sta       ,y+
                    bne       lsa.f1
                    inc       <nent
                    lbsr      output
lsa8                inc       <shown
                    bra       lsa9
lsa.err             ldx       ,s
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
lsa9                puls      x,y,pc

lsdir               clr       <nent
                    leax      names,u
                    stx       <nextnm
lsd1                lda       <dpath
                    leax      dent,u
                    lbsr      readdir
                    bcs       lsd.end
                    lda       ,x
                    cmpa      #'.
                    bne       lsd3
                    tst       <o.a
                    bne       lsd3
                    tst       <o.uA
                    beq       lsd1
                    tst       1,x
                    beq       lsd1
                    ldd       ,x
                    cmpd      #"..
                    bne       lsd3
                    tst       2,x
                    beq       lsd1
lsd3                lda       <nent
                    cmpa      #MAXENT
                    bhs       lsd.full
                    lbsr      strlen
                    addd      #4
                    addd      <nextnm
                    pshs      d
                    leay      names+NAMESZ,u
                    cmpy      ,s++
                    blo       lsd.full
                    ldb       <nent
                    lbsr      eaddr
                    ldy       <nextnm
                    sty       ,x
                    leax      dent,u
                    ldd       DE.LSN,x
                    std       ,y++
                    lda       DE.LSN+2,x
                    sta       ,y+
lsd4                lda       ,x+
                    sta       ,y+
                    bne       lsd4
                    sty       <nextnm
                    inc       <nent
                    bra       lsd1
lsd.full            ldb       #E$MemFul
                    bra       lsd.err
lsd.end             cmpb      #E$EOF
                    beq       lsd5
lsd.err             ldx       #0
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
lsd5                bsr       sort
                    lbra      output

sort                ldb       #1
sort1               cmpb      <nent
                    bhs       sort9
                    pshs      b
                    bsr       eaddr
                    ldy       ,x
sort2               pshs      x
                    leax      ents,u
                    cmpx      ,s
                    puls      x
                    beq       sort4
                    pshs      x,y
                    ldx       -2,x
                    leax      3,x
                    leay      3,y
                    bsr       strcmp
                    puls      x,y
                    bls       sort4
                    ldd       -2,x
                    std       ,x
                    leax      -2,x
                    bra       sort2
sort4               sty       ,x
                    puls      b
                    incb
                    bra       sort1
sort9               rts

eaddr               leax      ents,u
                    pshs      a
                    clra
                    aslb
                    rola
                    leax      d,x
                    puls      a,pc

strcmp              pshs      x,y
scmp1               lda       ,x+
                    cmpa      ,y+
                    bne       scmp9
                    tsta
                    bne       scmp1
scmp9               puls      x,y,pc

entptr              pshs      b
                    tst       <o.r
                    beq       entp1
                    comb
                    addb      <nent
entp1               bsr       eaddr
                    ldx       ,x
                    puls      b,pc

output              lda       <nent
                    lbeq      out9
                    tst       <cols
                    lbeq      out.lines
                    clr       <colw
                    clrb
outc1               bsr       entptr
                    leax      3,x
                    pshs      b
                    lbsr      strlen
                    cmpb      <colw
                    bls       outc2
                    stb       <colw
outc2               puls      b
                    incb
                    cmpb      <nent
                    blo       outc1
                    lda       <colw
                    adda      #2
                    tst       <o.F
                    beq       outc3
                    inca
outc3               tst       <o.i
                    beq       outc4
                    adda      #6
outc4               sta       <colw
                    lda       <termw
                    clrb
outc5               incb
                    suba      <colw
                    bcc       outc5
                    decb
                    bne       outc6
                    incb
outc6               stb       <cols
                    lda       <nent
                    adda      <cols
                    deca
                    clrb
outc7               incb
                    suba      <cols
                    bcc       outc7
                    decb
                    stb       <rows
                    clr       <row
outc8               clr       <col
outc9               bsr       cindex
                    bhs       outc.nl
                    lbsr      entry
                    inc       <col
                    lda       <col
                    cmpa      <cols
                    bhs       outc.nl
                    bsr       cindex
                    bhs       outc.nl
                    lda       <colw
                    suba      <wr
outc10              pshs      a
                    lda       #C$SPAC
                    lbsr      putc
                    puls      a
                    deca
                    bne       outc10
                    bra       outc9
outc.nl             lbsr      putnl
                    inc       <row
                    lda       <row
                    cmpa      <rows
                    blo       outc8
                    rts
cindex              lda       <col
                    ldb       <rows
                    mul
                    addb      <row
                    cmpb      <nent
                    rts
out.lines           clrb
outl1               bsr       entry
                    lbsr      putnl
                    incb
                    cmpb      <nent
                    blo       outl1
out9                rts

entry               pshs      b,x
                    lbsr      entptr
                    clr       <wr
                    tst       <needfd
                    beq       ent1
                    bsr       getfd
ent1                tst       <o.i
                    beq       ent2
                    clr       <lsn4
                    ldd       ,x
                    std       <lsn4+1
                    lda       2,x
                    sta       <lsn4+3
                    pshs      x
                    leax      lsn4,u
                    lda       #5
                    sta       <putw
                    lbsr      putul
                    puls      x
                    lda       #C$SPAC
                    lbsr      putc
                    lda       #6
                    sta       <wr
ent2                tst       <o.l
                    beq       ent3
                    lbsr      long
ent3                leax      3,x
                    lbsr      strlen
                    addb      <wr
                    stb       <wr
                    lbsr      puts
                    tst       <o.F
                    beq       ent9
                    lda       fd+FD.ATT,u
                    ldb       #'/
                    bita      #DIR.
                    bne       ent4
                    ldb       #'*
                    bita      #EXEC.
                    beq       ent9
ent4                tfr       b,a
                    lbsr      putc
                    inc       <wr
ent9                puls      b,x,pc

getfd               lda       <dpath
                    cmpa      #$FF
                    beq       getfd9
                    pshs      b,y
                    leay      ,x
                    leax      fd,u
                    ldb       #16
                    lbsr      getfdi
                    leax      ,y
                    puls      b,y
                    bcc       getfd9
                    pshs      b,x
                    ldb       #16
                    leax      fd,u
getfd1              clr       ,x+
                    decb
                    bne       getfd1
                    puls      b,x
getfd9              rts

long                pshs      x
                    lda       fd+FD.ATT,u
                    ldb       #'-
                    bita      #DIR.
                    beq       long1
                    ldb       #'d
long1               exg       a,b
                    lbsr      putc
                    exg       a,b
                    bsr       rwx
                    pshs      a
                    bsr       rwx
                    puls      a
                    bsr       rwx
                    lda       #3
                    sta       <putw
                    ldb       fd+FD.LNK,u
                    clra
                    lbsr      putu
                    lda       #4
                    sta       <putw
                    ldb       fd+FD.OWN+1,u
                    clra
                    lbsr      putu
                    ldb       fd+FD.OWN,u
                    clra
                    lbsr      putu
                    lda       #9
                    sta       <putw
                    leax      fd+FD.SIZ,u
                    lbsr      putul
                    lda       #C$SPAC
                    lbsr      putc
                    ldb       fd+FD.DAT+1,u
                    decb
                    cmpb      #12
                    blo       long2
                    clrb
long2               lda       #3
                    mul
                    leax      months,pcr
                    abx
                    ldb       #3
long3               lda       ,x+
                    lbsr      putc
                    decb
                    bne       long3
                    lda       #3
                    sta       <putw
                    ldb       fd+FD.DAT+2,u
                    clra
                    lbsr      putu
                    lda       #C$SPAC
                    lbsr      putc
                    lda       fd+FD.DAT,u
                    cmpa      <now
                    bne       long4
                    lda       fd+FD.DAT+3,u
                    bsr       put2
                    lda       #':
                    lbsr      putc
                    lda       fd+FD.DAT+4,u
                    bsr       put2
                    bra       long5
long4               lda       #5
                    sta       <putw
                    ldb       fd+FD.DAT,u
                    clra
                    addd      #1900
                    lbsr      putu
long5               lda       #C$SPAC
                    lbsr      putc
                    puls      x,pc

rwx                 pshs      a
                    ldb       #'r
                    bsr       rwx1
                    ldb       #'w
                    bsr       rwx1
                    ldb       #'x
                    bsr       rwx1
                    puls      a,pc
rwx1                lsr       2,s
                    bcs       rwx2
                    ldb       #'-
rwx2                exg       a,b
                    lbsr      putc
                    exg       a,b
                    rts

put2                pshs      d
                    tfr       a,b
                    lda       #'0-1
put21               inca
                    subb      #10
                    bcc       put21
                    lbsr      putc
                    addb      #10+'0
                    tfr       b,a
                    lbsr      putc
                    puls      d,pc

months              fcc       "JanFebMarAprMayJunJulAugSepOctNovDec"

                    emod
eom                 equ       *
                    end
