* tee: copy the standard input to the standard output and files

                    use       unixtools.inc

edition             set       1

ARGMAX              set       12
INSZ                set       255

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
o.a                 rmb       1
status              rmb       1
npath               rmb       1
paths               rmb       ARGMAX
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
                    rmb       150
size                equ       .

name                fcs       /tee/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/outblk.asm
                    use       lib/in.asm
                    use       lib/err.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'a,o.a
                    fcb       0

main                leay      opttab,pcr
                    lbsr      options
                    bcc       main1
                    ldb       #EXIT_FAIL
                    rts
main1               leay      ,x
main2               ldx       ,y++
                    beq       main4
                    pshs      x,y
                    leay      pathbuf,u
                    lbsr      fixpath
                    bsr       openw
                    puls      x,y
                    bcc       main3
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    bra       main2
main3               ldb       <npath
                    leax      paths,u
                    sta       b,x
                    inc       <npath
                    bra       main2
main4               lbsr      fill
                    bcs       main9
                    lbsr      putblk
                    clrb
main5               cmpb      <npath
                    bhs       main4
                    pshs      b
                    leax      paths,u
                    lda       b,x
                    leax      inbuf,u
                    os9       I$Write
                    puls      b
                    incb
                    bra       main5
main9               ldb       <status
                    rts

openw               pshs      x
                    tst       <o.a
                    bne       ow.a
                    lda       #WRITE.
                    ldb       #READ.+WRITE.+PREAD.
                    os9       I$Create
                    bcc       ow9
                    cmpb      #E$CEF
                    bne       ow.e
                    ldx       ,s
                    lda       #WRITE.
                    os9       I$Open
                    bcs       ow.e
                    pshs      a,u
                    ldb       #SS.Size
                    ldx       #0
                    ldu       #0
                    os9       I$SetStt
                    puls      a,u
                    bra       ow8
ow.a                lda       #WRITE.
                    os9       I$Open
                    bcc       ow.a1
                    cmpb      #E$PNNF
                    bne       ow.e
                    ldx       ,s
                    lda       #WRITE.
                    ldb       #READ.+WRITE.+PREAD.
                    os9       I$Create
                    bra       ow8
ow.a1               pshs      a,u
                    ldb       #SS.Size
                    os9       I$GetStt
                    bcs       ow.a2
                    lda       ,s
                    os9       I$Seek
ow.a2               puls      a,u
ow8                 bcs       ow.e
ow9                 puls      x,pc
ow.e                puls      x
                    orcc      #Carry
                    rts

                    emod
eom                 equ       *
                    end
