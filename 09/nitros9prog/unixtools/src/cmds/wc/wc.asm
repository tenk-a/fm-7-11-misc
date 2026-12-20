* wc: count lines, words and bytes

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
                    use       lib/strvar.asm
o.l                 rmb       1
o.w                 rmb       1
o.c                 rmb       1
lastcr              rmb       1
status              rmb       1
inword              rmb       1
nfile               rmb       1
cnt                 rmb       12
tot                 rmb       12
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
                    rmb       150
size                equ       .

name                fcs       /wc/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'l,o.l
                    fcb       'w,o.w
                    fcb       'c,o.c
                    fcb       0
dash                fcn       "-"
totaln              fcn       "total"

main                leay      opttab,pcr
                    lbsr      options
                    bcc       main1
                    ldb       #EXIT_FAIL
                    rts
main1               leay      ,x
                    lda       <o.l
                    ora       <o.w
                    ora       <o.c
                    bne       main2
                    inc       <o.l
                    inc       <o.w
                    inc       <o.c
main2               tst       <argc
                    bne       main3
                    leax      dash,pcr
                    bsr       wcname
                    bra       main9
main3               ldx       ,y++
                    beq       main8
                    bsr       wcname
                    inc       <nfile
                    bra       main3
main8               lda       <nfile
                    cmpa      #2
                    blo       main9
                    leax      tot,u
                    leay      totaln,pcr
                    lbsr      show
main9               ldb       <status
                    rts

wcname              pshs      x,y
                    leay      cnt,u
                    ldb       #12
wcn1                clr       ,y+
                    decb
                    bne       wcn1
                    clr       <inword
                    lda       ,x
                    cmpa      #'-
                    bne       wcn2
                    tst       1,x
                    bne       wcn2
                    clr       <inpath
                    bsr       count
                    ldy       #0
                    bra       wcn5
wcn2                leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    bcc       wcn3
                    ldx       ,s
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    puls      x,y,pc
wcn3                sta       <inpath
                    bsr       count
                    lda       <inpath
                    os9       I$Close
                    ldy       ,s
wcn5                leax      cnt,u
                    bsr       show
                    leay      tot,u
                    bsr       add4
                    leax      4,x
                    leay      4,y
                    bsr       add4
                    leax      4,x
                    leay      4,y
                    bsr       add4
                    puls      x,y,pc

add4                ldd       2,y
                    addd      2,x
                    std       2,y
                    ldd       ,y
                    adcb      1,x
                    adca      ,x
                    std       ,y
                    rts

count               lbsr      inreset
                    clr       <lastcr
cnt1                lbsr      getc
                    bcs       cnt9
                    leax      cnt+8,u
                    bsr       inc4
                    cmpa      #C$LF
                    bne       cnt1a
                    tst       <lastcr
                    beq       cnt1b
                    clr       <lastcr
                    bra       cnt2
cnt1a               cmpa      #C$CR
                    bne       cnt1c
                    ldb       #1
                    stb       <lastcr
                    bra       cnt1d
cnt1b               clr       <lastcr
                    bra       cnt1d
cnt1c               clr       <lastcr
                    cmpa      #NL
                    bne       cnt2
cnt1d               leax      cnt,u
                    bsr       inc4
cnt2                cmpa      #C$SPAC
                    beq       cnt3
                    cmpa      #9
                    beq       cnt3
                    cmpa      #NL
                    beq       cnt3
                    cmpa      #C$CR
                    beq       cnt3
                    cmpa      #C$LF
                    beq       cnt3
                    tst       <inword
                    bne       cnt1
                    inc       <inword
                    leax      cnt+4,u
                    bsr       inc4
                    bra       cnt1
cnt3                clr       <inword
                    bra       cnt1
cnt9                cmpb      #E$EOF
                    beq       cnt9a
                    ldx       #0
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
cnt9a               rts

inc4                inc       3,x
                    bne       inc49
                    inc       2,x
                    bne       inc49
                    inc       1,x
                    bne       inc49
                    inc       ,x
inc49               rts

show                pshs      x,y
                    lda       #7
                    sta       <putw
                    tst       <o.l
                    beq       sh1
                    lbsr      putul
sh1                 leax      4,x
                    tst       <o.w
                    beq       sh2
                    lbsr      putul
sh2                 leax      4,x
                    tst       <o.c
                    beq       sh3
                    lbsr      putul
sh3                 ldx       2,s
                    beq       sh9
                    lda       #C$SPAC
                    lbsr      putc
                    lbsr      puts
sh9                 lbsr      putnl
                    puls      x,y,pc

                    emod
eom                 equ       *
                    end
