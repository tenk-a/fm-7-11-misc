* touch: set the modification time to now, make missing files

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
FDN                 set       FD.Creat+3

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
o.c                 rmb       1
status              rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
fd                  rmb       FDN
now                 rmb       6
                    rmb       150
size                equ       .

name                fcs       /touch/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'c,o.c
                    fcb       0

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    leay      ,x
                    tst       <argc
                    beq       main.e
main1               ldx       ,y++
                    beq       main9
                    pshs      y
                    bsr       touch
                    puls      y
                    bra       main1
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

touch               pshs      x
                    leay      pathbuf,u
                    lbsr      fixpath
                    pshs      x
                    lda       #WRITE.
                    os9       I$Open
                    puls      x
                    bcc       t2
                    cmpb      #E$PNNF
                    bne       t.err
                    tst       <o.c
                    bne       t9
                    lda       #WRITE.
                    ldb       #READ.+WRITE.+PREAD.
                    os9       I$Create
                    bcs       t.err
                    os9       I$Close
                    bra       t9
t2                  pshs      a
                    leax      fd,u
                    ldy       #FDN
                    ldb       #SS.FD
                    os9       I$GetStt
                    bcs       t.cerr
                    leax      now,u
                    os9       F$Time
                    ldd       ,x
                    std       fd+FD.DAT,u
                    ldd       2,x
                    std       fd+FD.DAT+2,u
                    lda       4,x
                    sta       fd+FD.DAT+4,u
                    lda       ,s
                    leax      fd,u
                    ldy       #FDN
                    ldb       #SS.FD
                    os9       I$SetStt
                    bcs       t.cerr
                    puls      a
                    os9       I$Close
t9                  puls      x,pc
t.cerr              puls      a
                    pshs      b
                    os9       I$Close
                    puls      b
t.err               puls      x
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    rts

                    emod
eom                 equ       *
                    end
