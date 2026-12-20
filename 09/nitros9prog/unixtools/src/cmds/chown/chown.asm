* chown: change the owner of files

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
INSZ                set       255
LINESZ              set       128
FDN                 set       FD.Creat+3

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
status              rmb       1
setu                rmb       1
setg                rmb       1
user                rmb       1
group               rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
line                rmb       LINESZ
oname               rmb       32
fd                  rmb       FDN
                    rmb       150
size                equ       .

name                fcs       /chown/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/inopen.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm

passwd              fcn       "/etc/passwd"

main                lda       <argc
                    cmpa      #2
                    lblo      main.e
                    ldx       argv,u
                    leay      oname,u
                    ldb       #31
m1                  lda       ,x+
                    beq       m2
                    cmpa      #':
                    beq       m2
                    sta       ,y+
                    decb
                    bne       m1
m2                  clr       ,y
                    pshs      a
                    tst       oname,u
                    beq       m3
                    inc       <setu
                    lbsr      owner
                    bcs       m.bad1
m3                  puls      a
                    tsta
                    beq       m4
                    tst       ,x
                    beq       m4
                    lbsr      atou
                    bcs       main.bad
                    tsta
                    bne       main.bad
                    stb       <group
                    inc       <setg
m4                  leay      argv+2,u
m5                  ldx       ,y++
                    beq       m9
                    pshs      y
                    bsr       chone
                    puls      y
                    bra       m5
m9                  ldb       <status
                    rts
m.bad1              leas      1,s
main.bad            ldb       #E$IllArg
                    ldx       argv,u
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts

chone               pshs      x
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #WRITE.
                    os9       I$Open
                    bcs       co.err
                    pshs      a
                    ldb       #SS.FD
                    leax      fd,u
                    ldy       #FDN
                    os9       I$GetStt
                    bcs       co.cerr
                    tst       <setu
                    beq       co1
                    lda       <user
                    sta       fd+FD.OWN+1,u
co1                 tst       <setg
                    beq       co2
                    lda       <group
                    sta       fd+FD.OWN,u
co2                 lda       ,s
                    ldb       #SS.FD
                    leax      fd,u
                    ldy       #FDN
                    os9       I$SetStt
                    bcs       co.cerr
                    puls      a
                    os9       I$Close
                    puls      x,pc
co.cerr             puls      a
                    pshs      b
                    os9       I$Close
                    puls      b
co.err              puls      x
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    rts

owner               pshs      x
                    leax      oname,u
                    lda       ,x
                    cmpa      #'0
                    blo       ow1
                    cmpa      #'9
                    bhi       ow1
                    lbsr      atou
                    bcs       ow.no
                    tsta
                    bne       ow.no
                    stb       <user
                    bra       ow.ok
ow1                 leax      passwd,pcr
                    lbsr      openin
                    bcs       ow.no
ow2                 leax      line,u
                    ldd       #LINESZ
                    lbsr      getline
                    bcs       ow.nc
                    leay      oname,u
ow3                 lda       ,x+
                    cmpa      #':
                    beq       ow4
                    cmpa      ,y+
                    bne       ow2
                    bra       ow3
ow4                 tst       ,y
                    bne       ow2
ow5                 lda       ,x+
                    beq       ow2
                    cmpa      #':
                    bne       ow5
                    lbsr      atou
                    bcs       ow2
                    stb       <user
                    lbsr      closein
ow.ok               andcc     #^Carry
                    puls      x,pc
ow.nc               lbsr      closein
ow.no               orcc      #Carry
                    puls      x,pc

                    emod
eom                 equ       *
                    end
