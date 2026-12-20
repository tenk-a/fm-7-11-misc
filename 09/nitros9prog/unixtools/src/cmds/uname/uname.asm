* uname: the system name

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
o.a                 rmb       1
o.s                 rmb       1
o.n                 rmb       1
o.r                 rmb       1
o.v                 rmb       1
o.m                 rmb       1
any                 rmb       1
osnm                rmb       2
instnm              rmb       2
                    use       lib/bufs.asm
                    rmb       100
size                equ       .

name                fcs       /uname/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/opt.asm
                    use       lib/err.asm

opttab              fcb       'a,o.a
                    fcb       's,o.s
                    fcb       'n,o.n
                    fcb       'r,o.r
                    fcb       'v,o.v
                    fcb       'm,o.m
                    fcb       0
initn               fcs       /init/
nodename            fcn       "nitrosix9"
unknown             fcn       "unknown"
osdef               fcn       "OS-9"

main                leay      opttab,pcr
                    lbsr      options
                    bcc       main1
                    ldb       #EXIT_FAIL
                    rts
main1               lda       <o.a
                    beq       main2
                    sta       <o.s
                    sta       <o.n
                    sta       <o.r
                    sta       <o.v
                    sta       <o.m
main2               lda       <o.s
                    ora       <o.n
                    ora       <o.r
                    ora       <o.v
                    ora       <o.m
                    bne       main3
                    inc       <o.s
main3               pshs      u
                    leax      initn,pcr
                    clra
                    os9       F$Link
                    tfr       u,x
                    puls      u
                    bcs       main4
                    ldd       OSName,x
                    lbsr      initval
                    sty       <osnm
                    ldd       InstallName,x
                    lbsr      initval
                    sty       <instnm
main4               tst       <o.s
                    beq       m.n
                    ldx       <osnm
                    bne       m.s1
                    leax      osdef,pcr
m.s1                lda       #'/
                    bsr       field
m.n                 tst       <o.n
                    beq       m.r
                    lbsr      blank
                    leax      nodename,pcr
                    lbsr      puts
m.r                 tst       <o.r
                    beq       m.v
                    ldx       <osnm
                    beq       m.r2
m.r1                lda       ,x+
                    beq       m.r2
                    cmpa      #'L
                    bne       m.r1
                    lda       ,x
                    cmpa      #'e
                    bne       m.r1
                    leax      5,x
                    lda       #C$SPAC
                    bsr       field
                    bra       m.v
m.r2                ldx       #0
                    bsr       field
m.v                 tst       <o.v
                    beq       m.m
                    ldx       <instnm
                    clra
                    bsr       field
m.m                 tst       <o.m
                    beq       m.9
                    ldx       <osnm
                    beq       m.m2
m.m1                lda       ,x+
                    beq       m.m2
                    cmpa      #'/
                    bne       m.m1
                    lda       #C$SPAC
                    bsr       field
                    bra       m.9
m.m2                ldx       #0
                    bsr       field
m.9                 lbsr      putnl
                    clrb
                    rts

* D = offset in the init module X; Y = the string, 0 if there is none
initval             ldy       #0
                    cmpd      #InstallName+2
                    blo       ins9
                    cmpd      M$Size,x
                    bhs       ins9
                    leay      d,x
ins9                rts

field               bsr       blank
                    leax      ,x
                    bne       fl1
                    leax      unknown,pcr
fl1                 pshs      a
fl2                 lda       ,x+
                    beq       fl9
                    cmpa      #C$SPAC
                    blo       fl9
                    cmpa      ,s
                    beq       fl9
                    lbsr      putc
                    bra       fl2
fl9                 puls      a,pc

blank               tst       <any
                    beq       bl1
                    pshs      a
                    lda       #C$SPAC
                    lbsr      putc
                    puls      a
bl1                 inc       <any
                    rts

                    emod
eom                 equ       *
                    end
