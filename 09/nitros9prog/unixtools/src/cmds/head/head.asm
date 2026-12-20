* head: the first lines of files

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
o.n                 rmb       2
lines               rmb       2
left                rmb       2
status              rmb       1
nops                rmb       1
shown               rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
                    rmb       150
size                equ       .

name                fcs       /head/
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
                    bsr       hdname
                    bra       main9
main2               ldx       ,y++
                    beq       main9
                    bsr       hdname
                    bra       main2
main9               ldb       <status
                    rts
main.bad            ldx       <o.n
                    ldb       #E$IllArg
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts

hdname              pshs      x,y
                    lda       <nops
                    cmpa      #2
                    blo       hdn1
                    tst       <shown
                    beq       hdn0
                    lbsr      putnl
hdn0                leax      hd1,pcr
                    lbsr      puts
                    ldx       ,s
                    lbsr      puts
                    leax      hd2,pcr
                    lbsr      puts
                    lbsr      putnl
                    ldx       ,s
hdn1                inc       <shown
                    lda       ,x
                    cmpa      #'-
                    bne       hdn2
                    tst       1,x
                    bne       hdn2
                    clr       <inpath
                    bsr       head
                    puls      x,y,pc
hdn2                leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    bcc       hdn3
                    ldx       ,s
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    puls      x,y,pc
hdn3                sta       <inpath
                    bsr       head
                    lda       <inpath
                    os9       I$Close
                    puls      x,y,pc

head                ldd       <lines
                    std       <left
                    beq       head9
                    lbsr      inreset
head1               lbsr      getct
                    bcs       head9
                    lbsr      putc
                    cmpa      #NL
                    bne       head1
                    ldd       <left
                    subd      #1
                    std       <left
                    bne       head1
head9               rts

                    emod
eom                 equ       *
                    end
