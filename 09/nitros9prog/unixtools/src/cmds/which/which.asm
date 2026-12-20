* which: where a command is

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
status              rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
cand                rmb       PATHMAX
                    rmb       150
size                equ       .

name                fcs       /which/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/path.asm
                    use       lib/env.asm

pathnm              fcn       "PATH"
defpath             fcn       "/bin:/usr/bin"

main                leay      argv,u
                    tst       <argc
                    beq       main.e
main1               ldx       ,y++
                    beq       main9
                    pshs      y
                    bsr       which
                    puls      y
                    bcc       main1
                    lda       #EXIT_FAIL
                    sta       <status
                    bra       main1
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

which               pshs      x
wh1                 lda       ,x+
                    beq       wh2
                    cmpa      #'/
                    bne       wh1
                    ldx       ,s
                    leay      cand,u
                    bsr       strcpy
                    bsr       there
                    bra       wh9
wh2                 leax      pathnm,pcr
                    lbsr      getenv
                    bcc       wh3
                    leax      defpath,pcr
wh3                 leay      cand,u
wh4                 lda       ,x
                    beq       wh5
                    cmpa      #':
                    beq       wh5
                    sta       ,y+
                    leax      1,x
                    pshs      y
                    leay      cand+PATHMAX-32,u
                    cmpy      ,s
                    puls      y
                    bhi       wh4
wh5                 pshs      x
                    leax      cand,u
                    pshs      x
                    cmpy      ,s++
                    bne       wh6
                    lda       #'.
                    sta       ,y+
wh6                 lda       #'/
                    sta       ,y+
                    ldx       2,s
                    bsr       strcpy
                    bsr       there
                    puls      x
                    bcc       wh9
                    lda       ,x
                    beq       wh.no
                    leax      1,x
                    bra       wh3
wh.no               orcc      #Carry
wh9                 puls      x,pc

there               leax      cand,u
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    bcs       th9
                    os9       I$Close
                    leax      cand,u
                    lbsr      puts
                    lbsr      putnl
                    andcc     #^Carry
th9                 rts

strcpy              pshs      a,x,y
sc1                 lda       ,x+
                    sta       ,y+
                    bne       sc1
                    puls      a,x,y,pc

                    emod
eom                 equ       *
                    end
