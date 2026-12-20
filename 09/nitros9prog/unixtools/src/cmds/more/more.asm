* more: a page at a time

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
INSZ                set       255

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
status              rmb       1
term                rmb       1
rows                rmb       1
cols                rmb       1
left                rmb       1
col                 rmb       1
quit                rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
opt                 rmb       32
opt2                rmb       32
key                 rmb       1
                    rmb       150
size                equ       .

name                fcs       /more/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/inopen.asm
                    use       lib/err.asm
                    use       lib/path.asm

dash                fcn       "-"
prompt              fcc       "--More--"
promptl             equ       *-prompt
erase               fcb       C$CR
                    fcc       "        "
                    fcb       C$CR
erasel              equ       *-erase

main                lda       #24-1
                    sta       <rows
                    lda       #80
                    sta       <cols
                    lda       #STDOUT
                    ldb       #SS.Opt
                    leax      opt,u
                    os9       I$GetStt
                    bcs       main1
                    lda       ,x
                    cmpa      #DT.SCF
                    bne       main1
                    inc       <term
                    lda       #STDOUT
                    ldb       #SS.ScSiz
                    os9       I$GetStt
                    bcs       main1
                    tfr       x,d
                    tsta
                    bne       main1
                    stb       <cols
                    tfr       y,d
                    decb
                    stb       <rows
main1               lda       <rows
                    sta       <left
                    leay      argv,u
                    tst       <argc
                    bne       main2
                    leax      dash,pcr
                    bsr       morefile
                    bra       main9
main2               ldx       ,y++
                    beq       main9
                    tst       <quit
                    bne       main9
                    pshs      y
                    bsr       morefile
                    puls      y
                    bra       main2
main9               ldb       <status
                    rts

morefile            lbsr      openin
                    bcc       mf1
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    rts
mf1                 clr       <col
mf2                 lbsr      getct
                    bcs       mf9
                    lbsr      putc
                    tst       <term
                    beq       mf2
                    cmpa      #NL
                    beq       mf3
                    inc       <col
                    lda       <col
                    cmpa      <cols
                    blo       mf2
mf3                 clr       <col
                    dec       <left
                    bne       mf2
                    bsr       ask
                    tst       <quit
                    beq       mf2
mf9                 lbra      closein

ask                 lbsr      flush
                    leax      prompt,pcr
                    ldy       #promptl
                    lda       #STDOUT
                    os9       I$Write
                    lda       #STDERR
                    ldb       #SS.Opt
                    leax      opt,u
                    os9       I$GetStt
                    bcs       ak1
                    leay      opt2,u
                    ldb       #32
ak0                 lda       ,x+
                    sta       ,y+
                    decb
                    bne       ak0
                    clr       opt2+PD.EKO-PD.OPT,u
                    clr       opt2+PD.PAU-PD.OPT,u
                    lda       #STDERR
                    ldb       #SS.Opt
                    leax      opt2,u
                    os9       I$SetStt
ak1                 lda       #STDERR
                    leax      key,u
                    ldy       #1
                    os9       I$Read
                    pshs      cc
                    lda       #STDERR
                    ldb       #SS.Opt
                    leax      opt,u
                    os9       I$SetStt
                    leax      erase,pcr
                    ldy       #erasel
                    lda       #STDOUT
                    os9       I$Write
                    puls      cc
                    bcs       ak.q
                    lda       key,u
                    cmpa      #'q
                    beq       ak.q
                    cmpa      #'Q
                    beq       ak.q
                    ldb       <rows
                    cmpa      #C$CR
                    bne       ak2
                    ldb       #1
ak2                 stb       <left
                    rts
ak.q                inc       <quit
                    rts

                    emod
eom                 equ       *
                    end
