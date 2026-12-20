* stty: terminal settings (of the standard input)

                    use       unixtools.inc

edition             set       1

ARGMAX              set       24

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
argp                rmb       2
neg                 rmb       1
                    use       lib/bufs.asm
opt                 rmb       32
                    rmb       150
size                equ       .

name                fcs       /stty/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm

K.FLAG              equ       1
K.CHAR              equ       2
K.NUM               equ       3
settab              fcn       "echo"
                    fcb       PD.EKO-PD.OPT,K.FLAG
                    fcn       "pause"
                    fcb       PD.PAU-PD.OPT,K.FLAG
                    fcn       "onlcr"
                    fcb       PD.ALF-PD.OPT,K.FLAG
                    fcn       "rows"
                    fcb       PD.PAG-PD.OPT,K.NUM
                    fcn       "intr"
                    fcb       PD.INT-PD.OPT,K.CHAR
                    fcn       "quit"
                    fcb       PD.QUT-PD.OPT,K.CHAR
                    fcn       "eof"
                    fcb       PD.EOF-PD.OPT,K.CHAR
                    fcn       "erase"
                    fcb       PD.BSP-PD.OPT,K.CHAR
                    fcn       "kill"
                    fcb       PD.DEL-PD.OPT,K.CHAR
                    fcn       "rprnt"
                    fcb       PD.RPR-PD.OPT,K.CHAR
                    fcb       0
undef               fcn       "undef"
dasha               fcn       "-a"

main                clra
                    ldb       #SS.Opt
                    leax      opt,u
                    os9       I$GetStt
                    lbcs      main.err
                    leay      argv,u
                    sty       <argp
                    ldx       ,y
                    beq       show
                    leay      dasha,pcr
                    lbsr      streq
                    beq       show
main1               ldy       <argp
                    ldx       ,y++
                    sty       <argp
                    leax      ,x
                    beq       main8
                    clr       <neg
                    lda       ,x
                    cmpa      #'-
                    bne       main2
                    inc       <neg
                    leax      1,x
main2               lbsr      find
                    bcs       main.bad
                    lda       1,y
                    cmpa      #K.FLAG
                    bne       main3
                    ldb       ,y
                    leax      opt,u
                    lda       <neg
                    eora      #1
                    sta       b,x
                    bra       main1
main3               tst       <neg
                    bne       main.bad
                    pshs      y
                    ldy       <argp
                    ldx       ,y++
                    sty       <argp
                    puls      y
                    leax      ,x
                    beq       main.bad
                    lda       1,y
                    cmpa      #K.NUM
                    bne       main4
                    pshs      y
                    lbsr      atou
                    puls      y
                    bcs       main.bad
                    tsta
                    bne       main.bad
                    bra       main5
main4               lbsr      charval
                    bcs       main.bad
main5               lda       ,y
                    leax      opt,u
                    stb       a,x
                    bra       main1
main8               clra
                    ldb       #SS.Opt
                    leax      opt,u
                    os9       I$SetStt
                    bcs       main.err
                    clrb
                    rts
main.bad            ldb       #E$IllArg
main.err            ldx       #0
                    lbsr      perr
                    ldb       #EXIT_FAIL
                    rts

show                leay      settab,pcr
sh1                 tst       ,y
                    beq       sh9
                    leax      ,y
sh2                 tst       ,y+
                    bne       sh2
                    pshs      x,y
                    ldb       ,y
                    leax      opt,u
                    ldb       b,x
                    lda       1,y
                    cmpa      #K.FLAG
                    bne       sh3
                    ldx       ,s
                    tstb
                    bne       sh2a
                    lda       #'-
                    lbsr      putc
sh2a                lbsr      puts
                    bra       sh8
sh3                 ldx       ,s
                    lbsr      puts
                    lda       #C$SPAC
                    lbsr      putc
                    ldy       2,s
                    lda       1,y
                    cmpa      #K.NUM
                    bne       sh4
                    clra
                    clr       <putw
                    lbsr      putu
                    bra       sh8
sh4                 lbsr      putchar
sh8                 lda       #';
                    lbsr      putc
                    lda       #C$SPAC
                    lbsr      putc
                    puls      x,y
                    leay      2,y
                    bra       sh1
sh9                 lbsr      putnl
                    clrb
                    rts

putchar             tstb
                    bne       pc1
                    leax      undef,pcr
                    lbra      puts
pc1                 cmpb      #$7F
                    bne       pc2
                    lda       #'^
                    lbsr      putc
                    lda       #'?
                    lbra      putc
pc2                 cmpb      #C$SPAC
                    bhs       pc3
                    lda       #'^
                    lbsr      putc
                    addb      #'@
pc3                 tfr       b,a
                    lbra      putc

charval             pshs      y
                    leay      undef,pcr
                    lbsr      streq
                    puls      y
                    bne       cv1
                    clrb
                    rts
cv1                 ldb       ,x
                    beq       cv.bad
                    cmpb      #'^
                    bne       cv8
                    ldb       1,x
                    beq       cv8
                    cmpb      #'?
                    bne       cv2
                    ldb       #$7F
                    bra       cv9
cv2                 andb      #$1F
                    bra       cv9
cv8                 tst       1,x
                    bne       cv.bad
cv9                 andcc     #^Carry
                    rts
cv.bad              orcc      #Carry
                    rts

find                leay      settab,pcr
fd1                 tst       ,y
                    beq       fd.no
                    lbsr      streq
                    beq       fd2
fd1a                tst       ,y+
                    bne       fd1a
                    leay      2,y
                    bra       fd1
fd2                 tst       ,y+
                    bne       fd2
                    andcc     #^Carry
                    rts
fd.no               orcc      #Carry
                    rts

streq               pshs      x,y
se1                 lda       ,x+
                    cmpa      ,y+
                    bne       se9
                    tsta
                    bne       se1
se9                 puls      x,y,pc

                    emod
eom                 equ       *
                    end
