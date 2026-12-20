* ps: list processes

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.e                 rmb       1
pid                 rmb       1
self                rmb       1
user                rmb       2
                    use       lib/bufs.asm
pdesc               rmb       512
mhdr                rmb       9
mname               rmb       32
                    rmb       150
size                equ       .

name                fcs       /ps/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/opt.asm

opttab              fcb       'e,o.e
                    fcb       0
header              fcn       "  PID PPID  UID PRI S CMD"
defunct             fcn       "<defunct>"
system              fcn       "(system)"

main                leay      opttab,pcr
                    lbsr      options
                    bcc       main1
                    ldb       #EXIT_FAIL
                    rts
main1               os9       F$ID
                    sty       <user
                    sta       <self
                    leax      pdesc,u
                    os9       F$GPrDsc
                    bcs       main.err
                    leax      header,pcr
                    lbsr      puts
                    lbsr      putnl
main2               inc       <pid
                    beq       main9
                    lda       <pid
                    leax      pdesc,u
                    os9       F$GPrDsc
                    bcs       main2
                    tst       <o.e
                    bne       main3
                    ldd       P$User,x
                    cmpd      <user
                    bne       main2
main3               bsr       show
                    bra       main2
main9               clrb
                    rts
main.err            ldx       #0
                    lbsr      perr
                    ldb       #EXIT_FAIL
                    rts

show                leax      pdesc,u
                    lda       #5
                    sta       <putw
                    ldb       P$ID,x
                    clra
                    lbsr      putu
                    ldb       P$PID,x
                    clra
                    lbsr      putu
                    ldd       P$User,x
                    lbsr      putu
                    lda       #4
                    sta       <putw
                    ldb       P$Prior,x
                    clra
                    lbsr      putu
                    lda       #C$SPAC
                    lbsr      putc
                    lda       P$State,x
                    ldb       #'Z
                    bita      #Dead
                    bne       sh1
                    ldb       #'T
                    bita      #Suspend
                    bne       sh1
                    ldb       #'R
                    pshs      a
                    lda       P$ID,x
                    cmpa      <self
                    puls      a
                    beq       sh1
                    ldb       #'S
                    bita      #TimSleep+SysState
                    bne       sh1
                    ldb       #'R
sh1                 tfr       b,a
                    lbsr      putc
                    lda       #C$SPAC
                    lbsr      putc
                    lda       P$State,x
                    bita      #Dead
                    bne       sh.dead
                    ldd       P$PModul,x
                    beq       sh.sys
                    pshs      u
                    leay      P$DATImg,x
                    tfr       y,d
                    ldx       P$PModul,x
                    pshs      d,x
                    ldy       #9
                    leau      mhdr,u
                    os9       F$CpyMem
                    ldu       4,s
                    bcs       sh.nn
                    ldd       mhdr+M$Name,u
                    addd      2,s
                    tfr       d,x
                    ldd       ,s
                    ldy       #32
                    leau      mname,u
                    os9       F$CpyMem
                    ldu       4,s
                    bcs       sh.nn
                    leas      4,s
                    puls      u
                    leax      mname,u
sh2                 lda       ,x+
                    bmi       sh3
                    lbsr      putc
                    bra       sh2
sh3                 anda      #$7F
                    lbsr      putc
                    lbra      putnl
sh.nn               leas      4,s
                    puls      u
sh.sys              leax      system,pcr
                    lbsr      puts
                    lbra      putnl
sh.dead             leax      defunct,pcr
                    lbsr      puts
                    lbra      putnl

                    emod
eom                 equ       *
                    end
