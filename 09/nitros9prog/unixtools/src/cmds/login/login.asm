* login: start the session of a user

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4
INSZ                set       255
LINESZ              set       128
NAMESZ              set       32
PRMSZ               set       512

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
uname               rmb       2
found               rmb       1
uid                 rmb       2
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
line                rmb       LINESZ
namebuf             rmb       NAMESZ
pw                  rmb       NAMESZ
pwin                rmb       NAMESZ
home                rmb       PATHMAX
shell               rmb       PATHMAX
opt                 rmb       32
prm                 rmb       PRMSZ
                    rmb       150
size                equ       .

name                fcs       /login/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/inopen.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm

passwd              fcn       "/etc/passwd"
askname             fcn       "login: "
askpw               fcn       "Password: "
defsh               fcn       "/bin/sh"
dashl               fcc       "-l"
                    fcb       C$CR
homenm              fcn       "HOME="
usernm              fcn       "USER="
lognm               fcn       "LOGNAME="
shellnm             fcn       "SHELL="
pwdnm               fcn       "PWD="

main                ldx       argv,u
                    bne       main1
                    leax      askname,pcr
                    leay      namebuf,u
                    clrb
                    lbsr      ask
                    lbcs      main.x
                    leax      namebuf,u
                    tst       ,x
                    lbeq      main.x
main1               stx       <uname
                    lbsr      lookup
                    tst       <found
                    beq       main2
                    lda       pw,u
                    beq       main3
                    cmpa      #'*
                    bne       main2
                    tst       pw+1,u
                    beq       main.no
main2               leax      askpw,pcr
                    leay      pwin,u
                    ldb       #1
                    lbsr      ask
                    lbcs      main.x
                    tst       <found
                    beq       main.no
                    leax      pw,u
                    leay      pwin,u
                    lbsr      streq
                    bne       main.no
main3               ldy       <uid
                    ldx       <uname
                    os9       F$SUser
                    bcc       main3a
                    cmpb      #E$UnkSvc
                    bne       main.err
main3a              leax      home,u
                    tst       ,x
                    beq       main4
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$ChgDir
                    bcs       main.herr
main4               leax      shell,u
                    leay      pathbuf,u
                    lbsr      fixpath
                    pshs      x
                    lbsr      mkprm
                    puls      x
                    lbsr      flush
                    pshs      u
                    tfr       d,y
                    leau      prm,u
                    lda       #Prgrm+Objct
                    clrb
                    os9       F$Chain
                    puls      u
                    leax      shell,u
                    bra       main.err
main.herr           leax      home,u
                    bra       main.err
main.no             ldb       #E$FNA
                    ldx       <uname
main.err            lbsr      perr
main.x              ldb       #EXIT_FAIL
                    rts

ask                 pshs      b,y
                    lbsr      puts
                    lbsr      flush
                    tst       ,s
                    beq       ak1
                    bsr       echo0
ak1                 clra
                    ldx       1,s
                    ldy       #NAMESZ-1
                    os9       I$ReadLn
                    pshs      cc,b,y
                    tst       4,s
                    beq       ak2
                    bsr       echo1
                    lbsr      putnl
ak2                 puls      cc,b,y
                    bcs       ak9
                    ldx       1,s
                    tfr       y,d
                    leax      d,x
                    clr       ,x
                    ldx       1,s
ak3                 lda       ,x+
                    beq       ak8
                    cmpa      #C$CR
                    beq       ak4
                    cmpa      #C$LF
                    bne       ak3
ak4                 clr       -1,x
ak8                 andcc     #^Carry
ak9                 puls      b,y,pc

echo0               clrb
                    bra       ec1
echo1               ldb       #1
ec1                 pshs      b
                    clra
                    leax      opt,u
                    ldb       #SS.Opt
                    os9       I$GetStt
                    bcs       ec9
                    lda       ,s
                    sta       PD.EKO-PD.OPT,x
                    clra
                    ldb       #SS.Opt
                    os9       I$SetStt
ec9                 puls      b,pc

lookup              leax      defsh,pcr
                    leay      shell,u
                    lbsr      strcpy
                    leax      passwd,pcr
                    lbsr      openin
                    bcs       lk9
lk1                 leax      line,u
                    ldd       #LINESZ
                    lbsr      getline
                    bcs       lk8
                    ldy       <uname
lk2                 lda       ,x+
                    beq       lk1
                    cmpa      #':
                    beq       lk3
                    cmpa      ,y+
                    beq       lk2
                    bra       lk1
lk3                 tst       ,y
                    bne       lk1
                    leay      pw,u
                    ldb       #NAMESZ
                    bsr       field
                    lbsr      atou
                    bcs       lk1
                    std       <uid
                    lda       ,x+
                    cmpa      #':
                    bne       lk5
                    lda       #':
                    bsr       skipf
                    bsr       skipf
                    leay      home,u
                    ldb       #PATHMAX
                    bsr       field
                    tst       ,x
                    beq       lk5
                    leay      shell,u
                    ldb       #PATHMAX
                    bsr       field
lk5                 inc       <found
lk8                 lbra      closein
lk9                 rts

field               decb
fd1                 lda       ,x
                    beq       fd9
                    leax      1,x
                    cmpa      #':
                    beq       fd9
                    tstb
                    beq       fd1
                    sta       ,y+
                    decb
                    bra       fd1
fd9                 clr       ,y
                    rts

skipf               pshs      a
sf1                 lda       ,x
                    beq       sf9
                    leax      1,x
                    cmpa      #':
                    bne       sf1
sf9                 puls      a,pc

strcpy              pshs      a,x,y
sc1                 lda       ,x+
                    sta       ,y+
                    bne       sc1
                    puls      a,x,y,pc

streq               pshs      x,y
sq1                 lda       ,x+
                    cmpa      ,y+
                    bne       sq9
                    tsta
                    bne       sq1
sq9                 puls      x,y,pc

mkprm               leay      prm,u
                    leax      dashl,pcr
mp1                 lda       ,x+
                    sta       ,y+
                    cmpa      #C$CR
                    bne       mp1
                    ldx       <envp
                    beq       mp5
mp2                 tst       ,x
                    beq       mp5
                    pshs      y
                    leay      homenm,pcr
                    bsr       isvar
                    beq       mp3
                    leay      usernm,pcr
                    bsr       isvar
                    beq       mp3
                    leay      lognm,pcr
                    bsr       isvar
                    beq       mp3
                    leay      shellnm,pcr
                    bsr       isvar
                    beq       mp3
                    leay      pwdnm,pcr
                    bsr       isvar
mp3                 puls      y
                    beq       mp4a
mp4                 lbsr      room
                    bcs       mp5
                    lda       ,x+
                    sta       ,y+
                    bne       mp4
                    bra       mp2
mp4a                tst       ,x+
                    bne       mp4a
                    bra       mp2
mp5                 leax      homenm,pcr
                    pshs      x
                    leax      home,u
                    bsr       putvar
                    leax      usernm,pcr
                    stx       ,s
                    ldx       <uname
                    bsr       putvar
                    leax      lognm,pcr
                    stx       ,s
                    ldx       <uname
                    bsr       putvar
                    leax      shellnm,pcr
                    stx       ,s
                    leax      shell,u
                    bsr       putvar
                    leax      home,u
                    tst       ,x
                    beq       mp6
                    leax      pwdnm,pcr
                    stx       ,s
                    leax      home,u
                    bsr       putvar
mp6                 leas      2,s
                    clr       ,y+
                    tfr       y,d
                    pshs      u
                    subd      ,s++
                    subd      #prm
                    rts

isvar               pshs      x,y
iv1                 lda       ,y+
                    beq       iv9
                    cmpa      ,x+
                    beq       iv1
iv9                 puls      x,y,pc

putvar              pshs      x
                    ldx       4,s
pv1                 lda       ,x+
                    beq       pv2
                    bsr       room
                    bcs       pv9
                    sta       ,y+
                    bra       pv1
pv2                 puls      x
pv3                 lda       ,x+
                    bsr       room
                    bcs       pv8
                    sta       ,y+
                    bne       pv3
                    rts
pv8                 clr       -1,y
                    rts
pv9                 puls      x,pc

room                pshs      x
                    leax      prm+PRMSZ-2,u
                    pshs      x
                    cmpy      ,s++
                    puls      x
                    bhs       rm.no
                    andcc     #^Carry
                    rts
rm.no               orcc      #Carry
                    rts

                    emod
eom                 equ       *
                    end
