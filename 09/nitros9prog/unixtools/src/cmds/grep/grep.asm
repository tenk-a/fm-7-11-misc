* grep: lines that match a pattern

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
INSZ                set       255
LINESZ              set       256

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
                    use       lib/regexvar.asm
o.i                 rmb       1
o.c                 rmb       1
o.v                 rmb       1
o.n                 rmb       1
o.l                 rmb       1
o.h                 rmb       1
o.q                 rmb       1
o.uE                rmb       1
status              rmb       1
names               rmb       1
pat                 rmb       2
fname               rmb       2
lineno              rmb       2
count               rmb       2
eof                 rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
line                rmb       LINESZ
                    rmb       300
size                equ       .

name                fcs       /grep/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm
                    use       lib/regex.asm

opttab              fcb       'i,o.i
                    fcb       'c,o.c
                    fcb       'v,o.v
                    fcb       'n,o.n
                    fcb       'l,o.l
                    fcb       'h,o.h
                    fcb       'q,o.q
                    fcb       'E,o.uE
                    fcb       0
dash                fcn       "-"

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    leay      ,x
                    lda       <o.i
                    sta       <rx.i
                    lda       <o.uE
                    sta       <rx.e
                    lda       #1
                    sta       <status
                    ldx       ,y++
                    beq       main.e
                    stx       <pat
                    lda       <argc
                    cmpa      #3
                    blo       main1
                    tst       <o.h
                    bne       main1
                    inc       <names
main1               cmpa      #2
                    bhs       main2
                    leax      dash,pcr
                    bsr       grname
                    bra       main9
main2               ldx       ,y++
                    beq       main9
                    bsr       grname
                    bra       main2
main9               ldb       <status
                    rts
main.e              ldb       #2
                    rts

grname              pshs      x,y
                    stx       <fname
                    lda       ,x
                    cmpa      #'-
                    bne       grn1
                    tst       1,x
                    bne       grn1
                    clr       <inpath
                    bsr       grfile
                    puls      x,y,pc
grn1                leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    bcc       grn2
                    ldx       ,s
                    lbsr      perr
                    lda       #2
                    sta       <status
                    puls      x,y,pc
grn2                sta       <inpath
                    bsr       grfile
                    lda       <inpath
                    os9       I$Close
                    puls      x,y,pc

grfile              ldd       #0
                    std       <lineno
                    std       <count
                    lbsr      inreset
gf1                 leax      line,u
                    ldd       #LINESZ
                    lbsr      getline
                    bcs       gf8
                    ldd       <lineno
                    addd      #1
                    std       <lineno
                    leax      line,u
                    ldy       <pat
                    lbsr      search
                    tfr       cc,a
                    tst       <o.v
                    beq       gf2
                    eora      #Zero
gf2                 bita      #Zero
                    beq       gf1
                    lda       <status
                    cmpa      #2
                    beq       gf3
                    clr       <status
gf3                 ldd       <count
                    addd      #1
                    std       <count
                    tst       <o.q
                    bne       gf8
                    tst       <o.l
                    bne       gf8
                    tst       <o.c
                    bne       gf1
                    tst       <names
                    beq       gf4
                    ldx       <fname
                    lbsr      puts
                    lda       #':
                    lbsr      putc
gf4                 tst       <o.n
                    beq       gf5
                    clr       <putw
                    ldd       <lineno
                    lbsr      putu
                    lda       #':
                    lbsr      putc
gf5                 leax      line,u
                    lbsr      puts
                    lbsr      putnl
                    bra       gf1
gf8                 tst       <o.q
                    bne       gf9
                    tst       <o.l
                    beq       gf8a
                    ldd       <count
                    beq       gf9
                    ldx       <fname
                    lbsr      puts
                    lbra      putnl
gf8a                tst       <o.c
                    beq       gf9
                    tst       <names
                    beq       gf8b
                    ldx       <fname
                    lbsr      puts
                    lda       #':
                    lbsr      putc
gf8b                clr       <putw
                    ldd       <count
                    lbsr      putu
                    lbra      putnl
gf9                 rts

                    emod
eom                 equ       *
                    end
