* kill: send a signal to processes

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
sig                 rmb       1
status              rmb       1
                    use       lib/bufs.asm
                    rmb       100
size                equ       .

name                fcs       /kill/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm

sigtab              fcs       "HUP"
                    fcb       1,S$HUP
                    fcs       "INT"
                    fcb       2,S$Intrpt
                    fcs       "QUIT"
                    fcb       3,S$Abort
                    fcs       "KILL"
                    fcb       9,S$Kill
                    fcs       "TERM"
                    fcb       15,S$Abort
                    fcs       "WAKE"
                    fcb       0,S$Wake
                    fcb       0
dashl               fcn       "-l"
dashs               fcn       "-s"

main                lda       #S$Abort
                    sta       <sig
                    leay      argv,u
                    ldx       ,y
                    beq       main.e
                    lda       ,x
                    cmpa      #'-
                    bne       main3
                    lda       1,x
                    cmpa      #'l
                    bne       main1
                    tst       2,x
                    lbeq      list
main1               cmpa      #'s
                    bne       main2
                    tst       2,x
                    bne       main2
                    leay      2,y
                    ldx       ,y
                    beq       main.e
                    bsr       signal
                    bcs       main.bad
                    leay      2,y
                    bra       main3
main2               leax      1,x
                    bsr       signal
                    bcs       main.bad
                    leay      2,y
main3               ldx       ,y++
                    beq       main.e
main4               pshs      x,y
                    lbsr      atou
                    bcs       main.bp
                    tsta
                    bne       main.bp
                    tfr       b,a
                    ldb       <sig
                    os9       F$Send
                    bcc       main5
main.bp1            ldx       ,s
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
main5               puls      x,y
                    ldx       ,y++
                    bne       main4
                    ldb       <status
                    rts
main.bp             ldb       #E$IllArg
                    bra       main.bp1
main.bad            ldb       #E$IllArg
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts

signal              pshs      x,y
                    lda       ,x
                    cmpa      #'0
                    blo       sg.n
                    cmpa      #'9
                    bhi       sg.n
                    lbsr      atou
                    bcs       sg.no
                    tsta
                    bne       sg.no
                    leay      sigtab,pcr
sg1                 tst       ,y
                    beq       sg.no
sg2                 tst       ,y+
                    bpl       sg2
                    cmpb      ,y
                    beq       sg.ok
                    leay      2,y
                    bra       sg1
sg.n                leay      sigtab,pcr
sg3                 tst       ,y
                    beq       sg.no
                    ldx       ,s
sg4                 lda       ,y+
                    pshs      a
                    anda      #$7F
                    ldb       ,x+
                    andb      #$DF
                    pshs      b
                    cmpa      ,s+
                    puls      a
                    bne       sg5
                    tsta
                    bpl       sg4
                    tst       ,x
                    beq       sg.ok
                    bra       sg6
sg5                 tsta
                    bmi       sg6
sg5a                tst       ,y+
                    bpl       sg5a
sg6                 leay      2,y
                    bra       sg3
sg.ok               lda       1,y
                    sta       <sig
                    andcc     #^Carry
                    puls      x,y,pc
sg.no               orcc      #Carry
                    puls      x,y,pc

list                leay      sigtab,pcr
ls1                 tst       ,y
                    beq       ls9
ls2                 lda       ,y+
                    bmi       ls3
                    lbsr      putc
                    bra       ls2
ls3                 anda      #$7F
                    lbsr      putc
                    lda       #C$SPAC
                    lbsr      putc
                    leay      2,y
                    bra       ls1
ls9                 lbsr      putnl
                    clrb
                    rts

                    emod
eom                 equ       *
                    end
