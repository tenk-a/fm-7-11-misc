* tail: the last lines of files

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
INSZ                set       255
RINGSZ                set       4096

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.n                 rmb       2
lines               rmb       2
status              rmb       1
nops                rmb       1
shown               rmb       1
tpos                rmb       2
tlen                rmb       2
k                   rmb       2
cnt                 rmb       2
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
tbuf                rmb       RINGSZ
                    rmb       150
size                equ       .

name                fcs       /tail/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'n+$80,o.n
                    fcb       0
dash                fcn       "-"
hd1                 fcn       "==> "
hd2                 fcn       " <=="

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    leay      ,x
                    ldd       #10
                    std       <lines
                    ldx       <o.n
                    beq       main1
                    lbsr      atou
                    bcs       main.bad
                    std       <lines
main1               lda       <argc
                    sta       <nops
                    bne       main2
                    leax      dash,pcr
                    bsr       tlname
                    bra       main9
main2               ldx       ,y++
                    beq       main9
                    bsr       tlname
                    bra       main2
main9               ldb       <status
                    rts
main.bad            ldx       <o.n
                    ldb       #E$IllArg
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts

tlname              pshs      x,y
                    lda       <nops
                    cmpa      #2
                    blo       tln1
                    tst       <shown
                    beq       tln0
                    lbsr      putnl
tln0                leax      hd1,pcr
                    lbsr      puts
                    ldx       ,s
                    lbsr      puts
                    leax      hd2,pcr
                    lbsr      puts
                    lbsr      putnl
                    ldx       ,s
tln1                inc       <shown
                    lda       ,x
                    cmpa      #'-
                    bne       tln2
                    tst       1,x
                    bne       tln2
                    clr       <inpath
                    bsr       tail
                    puls      x,y,pc
tln2                leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    bcc       tln3
                    ldx       ,s
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    puls      x,y,pc
tln3                sta       <inpath
                    bsr       tail
                    lda       <inpath
                    os9       I$Close
                    puls      x,y,pc

tail                ldd       #0
                    std       <tpos
                    std       <tlen
                    lbsr      inreset
tl1                 lbsr      getct
                    bcs       tl2
                    pshs      a
                    leax      tbuf,u
                    ldd       <tpos
                    leax      d,x
                    puls      a
                    sta       ,x
                    ldd       <tpos
                    addd      #1
                    anda      #(RINGSZ-1)/256
                    std       <tpos
                    ldd       <tlen
                    cmpd      #RINGSZ
                    bhs       tl1
                    addd      #1
                    std       <tlen
                    bra       tl1
tl2                 ldd       #0
                    std       <k
                    std       <cnt
                    ldd       <lines
                    beq       tl9
                    ldd       <tlen
                    beq       tl9
                    bsr       back
                    cmpa      #NL
                    bne       tl3
                    ldd       #1
                    std       <k
tl3                 ldd       <k
                    cmpd      <tlen
                    bhs       tl5
                    bsr       back
                    cmpa      #NL
                    bne       tl4
                    ldd       <cnt
                    addd      #1
                    std       <cnt
                    cmpd      <lines
                    beq       tl5
tl4                 ldd       <k
                    addd      #1
                    std       <k
                    bra       tl3
tl5                 ldd       <k
                    beq       tl9
                    ldd       <tpos
                    subd      <k
                    anda      #(RINGSZ-1)/256
tl6                 pshs      d
                    leax      tbuf,u
                    leax      d,x
                    lda       ,x
                    lbsr      putc
                    ldd       <k
                    subd      #1
                    std       <k
                    puls      d
                    beq       tl9
                    addd      #1
                    anda      #(RINGSZ-1)/256
                    bra       tl6
tl9                 rts

back                ldd       <tpos
                    subd      #1
                    subd      <k
                    anda      #(RINGSZ-1)/256
                    leax      tbuf,u
                    lda       d,x
                    rts

                    emod
eom                 equ       *
                    end
