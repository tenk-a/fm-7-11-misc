* chmod: change the permissions

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
status              rmb       1
attr                rmb       1
who                 rmb       1
perm                rmb       1
op                  rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
                    rmb       150
size                equ       .

name                fcs       /chmod/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/path.asm
                    use       lib/setattr.asm

main                lda       <argc
                    cmpa      #2
                    blo       main.e
                    leay      argv+2,u
main1               ldx       ,y++
                    beq       main9
                    pshs      y
                    bsr       chone
                    puls      y
                    bra       main1
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

chone               pshs      x
                    leay      pathbuf,u
                    lbsr      fixpath
                    pshs      x
                    lda       #READ.
                    os9       I$Open
                    puls      x
                    bcc       ch1
                    lda       #DIR.+READ.
                    os9       I$Open
                    bcs       ch.err
ch1                 pshs      a
                    leax      attr,u
                    ldy       #1
                    ldb       #SS.FD
                    os9       I$GetStt
                    bcs       ch.cerr
                    ldx       argv,u
                    bsr       newmode
                    bcs       ch.cerr
                    lda       ,s
                    ldb       <attr
                    lbsr      setattr
                    bcs       ch.cerr
                    puls      a
                    os9       I$Close
                    puls      x,pc
ch.cerr             puls      a
                    pshs      b
                    os9       I$Close
                    puls      b
ch.err              puls      x
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    rts

newmode             lda       ,x
                    cmpa      #'0
                    blo       nm.sym
                    cmpa      #'7
                    bhi       nm.sym
                    pshs      x
nm.o1               lda       ,x+
                    beq       nm.o2
                    cmpa      #'0
                    blo       nm.obad
                    cmpa      #'7
                    bhi       nm.obad
                    bra       nm.o1
nm.o2               leax      -1,x
                    tfr       x,d
                    subd      ,s
                    clr       ,-s
                    cmpd      #3
                    blo       nm.o3
                    lda       -3,x
                    suba      #'0
                    bsr       oct2os
                    sta       ,s
nm.o3               lda       -1,x
                    suba      #'0
                    bsr       oct2os
                    asla
                    asla
                    asla
                    ora       ,s+
                    pshs      a
                    lda       <attr
                    anda      #DIR.+SHARE.
                    ora       ,s+
                    sta       <attr
                    leas      2,s
                    andcc     #^Carry
                    rts
nm.obad             puls      x
nm.bad              ldb       #E$IllArg
                    orcc      #Carry
                    rts
nm.sym              clr       <who
nm.s1               lda       ,x+
                    cmpa      #'u
                    bne       nm.s2
                    lda       #1
                    bra       nm.s4
nm.s2               cmpa      #'g
                    beq       nm.s3
                    cmpa      #'o
                    beq       nm.s3
                    cmpa      #'a
                    bne       nm.s5
                    lda       #3
                    bra       nm.s4
nm.s3               lda       #2
nm.s4               ora       <who
                    sta       <who
                    bra       nm.s1
nm.s5               tst       <who
                    bne       nm.s6
                    ldb       #3
                    stb       <who
nm.s6               cmpa      #'+
                    beq       nm.s7
                    cmpa      #'-
                    beq       nm.s7
                    cmpa      #'=
                    bne       nm.bad
nm.s7               sta       <op
                    clr       <perm
nm.s8               lda       ,x+
                    ldb       #1
                    cmpa      #'r
                    beq       nm.s9
                    ldb       #2
                    cmpa      #'w
                    beq       nm.s9
                    ldb       #4
                    cmpa      #'x
                    bne       nm.s10
nm.s9               orb       <perm
                    stb       <perm
                    bra       nm.s8
nm.s10              pshs      a
                    clr       ,-s
                    clr       ,-s
                    lda       <who
                    bita      #1
                    beq       nm.s11
                    lda       <perm
                    ora       1,s
                    sta       1,s
                    lda       #READ.+WRITE.+EXEC.
                    ora       ,s
                    sta       ,s
nm.s11              lda       <who
                    bita      #2
                    beq       nm.s12
                    lda       <perm
                    asla
                    asla
                    asla
                    ora       1,s
                    sta       1,s
                    lda       #PREAD.+PWRIT.+PEXEC.
                    ora       ,s
                    sta       ,s
nm.s12              ldb       <op
                    lda       <attr
                    cmpb      #'+
                    bne       nm.s13
                    ora       1,s
                    bra       nm.s15
nm.s13              cmpb      #'-
                    bne       nm.s14
                    lda       1,s
                    coma
                    anda      <attr
                    bra       nm.s15
nm.s14              lda       ,s
                    coma
                    anda      <attr
                    ora       1,s
nm.s15              sta       <attr
                    leas      2,s
                    puls      a
                    tsta
                    beq       nm.ok
                    cmpa      #',
                    lbeq      nm.sym
                    lbra      nm.bad
nm.ok               andcc     #^Carry
                    rts

oct2os              pshs      b
                    clrb
                    bita      #4
                    beq       o2a
                    orb       #READ.
o2a                 bita      #2
                    beq       o2b
                    orb       #WRITE.
o2b                 bita      #1
                    beq       o2c
                    orb       #EXEC.
o2c                 tfr       b,a
                    puls      b,pc

                    emod
eom                 equ       *
                    end
