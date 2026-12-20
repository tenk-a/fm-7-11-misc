* echo: write the arguments

                    use       unixtools.inc

edition             set       1

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
nflag               rmb       1
eflag               rmb       1
                    use       lib/bufs.asm
                    rmb       128
size                equ       .

name                fcs       /echo/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm

main                clr       <nflag
                    clr       <eflag
                    leay      argv,u
opt                 ldx       ,y
                    beq       args
                    lda       ,x+
                    cmpa      #'-
                    bne       args
                    tst       ,x
                    beq       args
opt1                lda       ,x+
                    beq       opt2
                    cmpa      #'n
                    beq       opt1
                    cmpa      #'e
                    beq       opt1
                    cmpa      #'E
                    beq       opt1
                    bra       args
opt2                ldx       ,y++
                    leax      1,x
opt3                lda       ,x+
                    beq       opt
                    cmpa      #'n
                    bne       opt4
                    sta       <nflag
                    bra       opt3
opt4                cmpa      #'e
                    bne       opt5
                    sta       <eflag
                    bra       opt3
opt5                clr       <eflag
                    bra       opt3
args                ldx       ,y++
                    beq       done
                    bra       arg1
args1               ldx       ,y++
                    beq       done
                    lda       #C$SPAC
                    lbsr      putc
arg1                tst       <eflag
                    bne       esc
                    lbsr      puts
                    bra       args1
done                tst       <nflag
                    bne       done9
                    lbsr      putnl
done9               clrb
                    rts

esc                 lda       ,x+
                    beq       args1
                    cmpa      #'\
                    bne       esc.put
                    lda       ,x+
                    beq       esc.bs
                    cmpa      #'c
                    beq       esc.stop
                    cmpa      #'0
                    beq       esc.oct
                    pshs      y
                    leay      esctab,pcr
esc1                ldb       ,y++
                    beq       esc.unk
                    pshs      b
                    cmpa      ,s+
                    bne       esc1
                    lda       -1,y
                    puls      y
                    bra       esc.put
esc.unk             puls      y
                    pshs      a
                    lda       #'\
                    lbsr      putc
                    puls      a
esc.put             lbsr      putc
                    bra       esc
esc.bs              leax      -1,x
                    lda       #'\
                    bra       esc.put
esc.stop            clrb
                    lbra      exit
esc.oct             clrb
                    pshs      b
esc.o1              lda       ,x
                    suba      #'0
                    blo       esc.o9
                    cmpa      #7
                    bhi       esc.o9
                    leax      1,x
                    pshs      a
                    aslb
                    aslb
                    aslb
                    addb      ,s+
                    inc       ,s
                    lda       ,s
                    cmpa      #3
                    blo       esc.o1
esc.o9              leas      1,s
                    tfr       b,a
                    bra       esc.put

esctab              fcb       '\,'\
                    fcb       'a,7
                    fcb       'b,8
                    fcb       'e,$1B
                    fcb       'f,$0C
                    fcb       'n,NL
                    fcb       'r,C$CR
                    fcb       't,9
                    fcb       'v,$0B
                    fcb       0

                    emod
eom                 equ       *
                    end
