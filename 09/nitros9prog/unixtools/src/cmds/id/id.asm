* id: the user and group of this process

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4
INSZ                set       255
LINESZ              set       128

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.u                 rmb       1
o.g                 rmb       1
o.n                 rmb       1
uid                 rmb       2
gid                 rmb       2
found               rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
line                rmb       LINESZ
uname               rmb       32
                    rmb       150
size                equ       .

                    ifne      WHOAMI
name                fcs       /whoami/
                    else
name                fcs       /id/
                    endc
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/inopen.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'u,o.u
                    fcb       'g,o.g
                    fcb       'n,o.n
                    fcb       0
passwd              fcn       "/etc/passwd"
rootnm              fcn       "root"
uideq               fcn       "uid="
gideq               fcn       " gid="

main
                    ifne      WHOAMI
                    inc       <o.u
                    inc       <o.n
                    else
                    leay      opttab,pcr
                    lbsr      options
                    bcc       main0
                    ldb       #EXIT_FAIL
                    rts
main0
                    endc
                    os9       F$ID
                    sty       <uid
                    lbsr      lookup
                    tst       <found
                    bne       main00
                    ldd       <uid
                    bne       main00
                    leax      rootnm,pcr
                    leay      uname,u
mr1                 lda       ,x+
                    sta       ,y+
                    bne       mr1
                    inc       <found
main00
                    tst       <o.u
                    beq       main2
                    tst       <o.n
                    beq       main1
                    tst       <found
                    beq       main1
                    leax      uname,u
                    lbsr      puts
                    bra       main9
main1               ldd       <uid
                    clr       <putw
                    lbsr      putu
                    bra       main9
main2               tst       <o.g
                    beq       main3
                    ldd       <gid
                    clr       <putw
                    lbsr      putu
                    bra       main9
main3               leax      uideq,pcr
                    lbsr      puts
                    ldd       <uid
                    clr       <putw
                    lbsr      putu
                    tst       <found
                    beq       main4
                    lda       #'(
                    lbsr      putc
                    leax      uname,u
                    lbsr      puts
                    lda       #')
                    lbsr      putc
main4               leax      gideq,pcr
                    lbsr      puts
                    ldd       <gid
                    lbsr      putu
main9               lbsr      putnl
                    clrb
                    rts

lookup              leax      passwd,pcr
                    lbsr      openin
                    bcs       lk9
lk1                 leax      line,u
                    ldd       #LINESZ
                    lbsr      getline
                    bcs       lk8
                    leay      uname,u
                    ldb       #31
lk2                 lda       ,x+
                    beq       lk1
                    cmpa      #':
                    beq       lk3
                    sta       ,y+
                    decb
                    bne       lk2
lk3                 clr       ,y
lk4                 lda       ,x+
                    beq       lk1
                    cmpa      #':
                    bne       lk4
                    lbsr      atou
                    bcs       lk1
                    cmpd      <uid
                    bne       lk1
                    lda       ,x+
                    cmpa      #':
                    bne       lk5
                    lbsr      atou
                    bcs       lk5
                    std       <gid
lk5                 inc       <found
lk8                 lbra      closein
lk9                 rts

                    emod
eom                 equ       *
                    end
