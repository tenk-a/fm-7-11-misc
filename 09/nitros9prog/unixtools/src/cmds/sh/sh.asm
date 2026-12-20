* sh: a Unix-like shell for OS-9

                    use       unixtools.inc

edition             set       1

ARGMAX              set       32
LINESZ              set       256
TOKSZ               set       768
PARSZ               set       768
VARSZ               set       1024
MAXW                set       64
MAXIN               set       4
MAXRD               set       6
MAXGL               set       60
MAXPL               set       8
GLSZ                set       768
BLKSZ               set       1024
MAXST               set       80
FORSZ               set       256
FUNCSZ              set       384

T.END               equ       0
T.WORD              equ       1
T.PIPE              equ       2
T.OR                equ       3
T.AMP               equ       4
T.AND               equ       5
T.SEMI              equ       6
T.LT                equ       7
T.GT                equ       8
T.GTGT              equ       9
T.ERR               equ       10
T.ERRAPP            equ       11
T.ERR2O             equ       12
T.O2ERR             equ       13

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/rdlnvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
                    use       lib/dirvar.asm
status              rmb       1
oldst               rmb       1
interact            rmb       1
quit                rmb       1
nin                 rmb       1
inpath              rmb       1
tokw                rmb       2
tokov               rmb       1
inq                 rmb       1
tokp                rmb       2
bg                  rmb       1
prevp               rmb       1
curp                rmb       1
sv0                 rmb       3
lastpid             rmb       1
ncmd                rmb       1
nrd                 rmb       1
varend              rmb       2
posc                rmb       1
posv                rmb       2
pos0                rmb       2
parlen              rmb       2
cflag               rmb       1
login               rmb       1
lexmore             rmb       1
skip                rmb       1
cwp                 rmb       2
cwwant              rmb       3
cwcur               rmb       3
cwpar               rmb       3
cwfound             rmb       1
wstart              rmb       2
lastbg              rmb       1
rdp                 rmb       2
inblk               rmb       1
bdepth              rmb       1
nst                 rmb       1
bnext               rmb       2
bfull               rmb       1
brk                 rmb       1
cont                rmb       1
forp                rmb       2
cspid               rmb       1
cspend              rmb       1
npl                 rmb       1
plpid               rmb       MAXPL
wglob               rmb       1
wsplit              rmb       1
wnosp               rmb       1
casep               rmb       1
stpre               rmb       1
mexact              rmb       1
ret                 rmb       1
ngl                 rmb       1
glnext              rmb       2
gldir               rmb       2
glpat               rmb       2
glpre               rmb       1
                    use       lib/bufs.asm
instk               rmb       MAXIN
linebuf             rmb       LINESZ
tokbuf              rmb       TOKSZ
cmdv                rmb       2*(MAXW+1)
rdtab               rmb       3*MAXRD
parbuf              rmb       PARSZ
varbuf              rmb       VARSZ
pathbuf             rmb       PATHMAX
cmdpath             rmb       PATHMAX
tmpbuf              rmb       PATHMAX
optbuf              rmb       32
cwdbuf              rmb       PATHMAX
rel                 rmb       PATHMAX
dent                rmb       DE.SZ
devnm               rmb       32
globpat             rmb       PATHMAX
globbuf             rmb       GLSZ
glptr               rmb       2*MAXGL
blkbuf              rmb       BLKSZ
stmts               rmb       2*MAXST
forbuf              rmb       FORSZ
funcbuf             rmb       FUNCSZ
csbuf               rmb       LINESZ
                    rmb       600
size                equ       .

name                fcs       /sh/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/rdln.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/dir.asm
                    use       sh/shvar.asm
                    use       sh/shcwd.asm
                    use       sh/shlex.asm
                    use       sh/shglob.asm
MATCHC              set       1
                    use       lib/match.asm
                    use       sh/shblk.asm
                    use       sh/shcs.asm
                    use       sh/shexec.asm
                    use       sh/shbi.asm

shname              fcn       "sh"
dashc               fcn       "-c"
dashl               fcn       "-l"
profile             fcn       "/dd/etc/profile"

main                leax      icpt,pcr
                    os9       F$Icpt
                    lda       #$FF
                    sta       <sv0
                    sta       <sv0+1
                    sta       <sv0+2
                    sta       <prevp
                    sta       <curp
                    lbsr      varinit
                    lbsr      cwdinit
                    lbsr      blkbegin
                    leax      forbuf,u
                    stx       <forp
                    leay      argv,u
                    leax      shname,pcr
                    stx       <pos0
                    lda       <argc
                    beq       main.i
                    ldx       ,y
                    pshs      y
                    leay      dashl,pcr
                    lbsr      streq
                    puls      y
                    bne       main.0
                    inc       <login
                    leay      2,y
                    lda       <argc
                    deca
                    sta       <argc
                    beq       main.i
                    ldx       ,y
main.0              pshs      y
                    leay      dashc,pcr
                    lbsr      streq
                    puls      y
                    bne       main.f
                    inc       <cflag
                    ldx       2,y
                    beq       main.x
                    leay      4,y
                    bsr       setpos
                    leay      linebuf,u
                    ldb       #LINESZ-1
main.c1             lda       ,x+
                    sta       ,y+
                    beq       main.c2
                    decb
                    bne       main.c1
                    clr       ,y
main.c2             lbsr      runline
                    bra       main.x
main.f              ldx       ,y
                    stx       <pos0
                    leay      2,y
                    bsr       setpos
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    bcc       main.f1
                    ldx       <pos0
                    lbsr      perr
                    ldb       #127
                    rts
main.f1             lbsr      pushin
                    bra       main.loop
main.i              bsr       setpos
                    clra
                    lbsr      pushin
                    lda       #STDIN
                    ldb       #SS.Opt
                    leax      optbuf,u
                    os9       I$GetStt
                    bcs       main.lg
                    lda       ,x
                    cmpa      #DT.SCF
                    bne       main.lg
                    inc       <interact
main.lg             tst       <login
                    beq       main.loop
                    leax      profile,pcr
                    lda       #READ.
                    os9       I$Open
                    bcs       main.loop
                    lbsr      pushin
main.loop           tst       <quit
                    bne       main.x
                    tst       <nin
                    beq       main.x
                    lbsr      prompt
                    lbsr      readln
                    bcc       main.l1
                    cmpb      #E$EOF
                    bne       main.l2
                    clr       <inblk
                    lbsr      popin
                    bra       main.loop
main.l2             tst       <interact
                    beq       main.l3
                    cmpb      #E$EOF
                    lbsr      putnl
                    bra       main.loop
main.l3             lbsr      popin
                    bra       main.loop
main.l1             clr       <ret
                    tst       <inblk
                    bne       main.b1
                    leax      linebuf,u
                    lbsr      blkstart
                    bne       main.b0
                    lbsr      runline
                    lbra      main.loop
main.b0             lbsr      blkbegin
                    leax      forbuf,u
                    stx       <forp
                    inc       <inblk
main.b1             leax      linebuf,u
                    lbsr      blkadd
                    tst       <bdepth
                    lbgt      main.loop
                    clr       <inblk
                    tst       <bfull
                    bne       main.bf
                    clra
                    ldb       <nst
                    lbsr      runblk
                    clr       <brk
                    clr       <cont
                    lbra      main.loop
main.bf             ldb       #E$MemFul
                    ldx       #0
                    lbsr      perr
                    lda       #2
                    sta       <status
                    lbra      main.loop
main.x              ldb       <status
                    rts

setpos              sty       <posv
                    clrb
setp1               tst       ,y
                    bne       setp2
                    tst       1,y
                    beq       setp3
setp2               incb
                    leay      2,y
                    bra       setp1
setp3               stb       <posc
                    rts

pushin              ldb       <nin
                    cmpb      #MAXIN
                    bhs       pushin9
                    leax      instk,u
                    sta       b,x
                    incb
                    stb       <nin
                    sta       <inpath
pushin9             rts

popin               ldb       <nin
                    beq       popin9
                    decb
                    stb       <nin
                    lda       <inpath
                    beq       popin1
                    os9       I$Close
popin1              ldb       <nin
                    beq       popin9
                    decb
                    leax      instk,u
                    lda       b,x
                    sta       <inpath
popin9              rts

prompt              tst       <interact
                    beq       prompt9
                    ldb       <nin
                    cmpb      #1
                    bne       prompt9
                    lbsr      flush
                    tst       <inblk
                    bne       prompt0
                    leax      ps1n,pcr
                    ldb       #3
                    lbsr      varget
                    bcc       prompt1
                    leax      ps1d,pcr
                    bra       prompt1
prompt0             leax      ps2n,pcr
                    ldb       #3
                    lbsr      varget
                    bcc       prompt1
                    leax      ps2d,pcr
prompt1             leay      ,x
                    lbsr      strlen
                    tfr       d,y
                    lda       #STDERR
                    os9       I$Write
prompt9             rts
ps1n                fcc       "PS1"
ps1d                fcn       "$ "
ps2n                fcc       "PS2"
ps2d                fcn       "> "

readln              leax      linebuf,u
                    ldy       #LINESZ-1
                    lda       <inpath
                    lbra      rdln

runline             leax      linebuf,u
runlx               clr       <skip
rl1                 lbsr      lex
                    bcs       rl.err
                    pshs      x
                    tst       <skip
                    bne       rl2
                    lbsr      exec
                    bra       rl3
rl2                 lbsr      findterm
rl3                 puls      x
                    clr       <skip
                    cmpa      #T.AND
                    bne       rl4
                    tst       <status
                    beq       rl5
                    inc       <skip
                    bra       rl5
rl4                 cmpa      #T.OR
                    bne       rl5
                    tst       <status
                    bne       rl5
                    inc       <skip
rl5                 tst       <quit
                    bne       rl9
                    tst       <lexmore
                    bne       rl1
rl9                 rts
rl.err              ldb       #E$BPNam
                    ldx       #0
                    lbsr      perr
                    lda       #2
                    sta       <status
                    rts

streq               pshs      x,y
streq1              lda       ,x+
                    cmpa      ,y+
                    bne       streq9
                    tsta
                    bne       streq1
streq9              puls      x,y,pc

icpt                rti

                    emod
eom                 equ       *
                    end
