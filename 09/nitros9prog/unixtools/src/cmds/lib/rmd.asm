* rmd.asm: remove an empty directory

rmdir1              pshs      d,x,y
                    lda       #DIR.+READ.
                    os9       I$Open
                    ldx       2,s
                    bcs       rmd.err
                    pshs      a
rmd1                lda       ,s
                    leax      dent,u
                    lbsr      readdir
                    bcs       rmd2
                    ldd       ,x
                    cmpd      #$2E00
                    beq       rmd1
                    cmpa      #'.
                    bne       rmd.full
                    cmpb      #'.
                    bne       rmd.full
                    tst       2,x
                    beq       rmd1
rmd.full            ldb       #E$DNE
                    bra       rmd.cerr
rmd2                cmpb      #E$EOF
                    bne       rmd.cerr
                    lda       #$FF-DIR.
                    bsr       rmd.att
                    bcs       rmd.cerr
                    puls      a
                    os9       I$Close
                    ldx       2,s
                    os9       I$Delete
                    bcc       rmd9
                    pshs      b
                    ldx       3,s
                    lda       #READ.
                    os9       I$Open
                    bcs       rmd3
                    pshs      a
                    lda       #$FF
                    orcc      #Carry
                    bsr       rmd.att
                    puls      a
                    os9       I$Close
rmd3                puls      b
                    bra       rmd.err
rmd.cerr            puls      a
                    pshs      b
                    os9       I$Close
                    puls      b
rmd.err             stb       1,s
                    orcc      #Carry
rmd9                puls      d,x,y,pc

rmd.att             pshs      a,cc
                    leas      -1,s
                    lda       5,s
                    leax      ,s
                    ldy       #1
                    ldb       #SS.FD
                    os9       I$GetStt
                    bcs       rmda9
                    ldb       ,s
                    lda       1,s
                    bita      #Carry
                    beq       rmda1
                    orb       #DIR.
                    bra       rmda2
rmda1               andb      2,s
rmda2               lda       5,s
                    leas      3,s
                    bra       setattr
rmda9               leas      3,s
                    rts

                    use       lib/setattr.asm
