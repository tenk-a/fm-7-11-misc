* sysgo: nitrosix9 system start; runs /dd/etc/rc, then login on the console
* each time it ends

                    use       unixtools.inc

edition             set       1

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    rmb       200
size                equ       .

name                fcs       /sysgo/
                    fcb       edition

DefDev              fcc       "/dd"
DevNL               fcb       C$CR
ExecDir             fcc       "/dd/bin"
                    fcb       C$CR
Shell               fcc       "sh"
                    fcb       C$CR
Rc                  fcc       "/dd/etc/rc"
                    fcb       C$CR
RcL                 equ       *-Rc
LgName              fcc       "login"
                    fcb       C$CR
LgPrm               fcb       C$CR
Init                fcs       /init/
DefTime             fcb       85,12,31,23,59,59

start               leax      icpt,pcr
                    os9       F$Icpt
                    pshs      u
                    leax      Init,pcr
                    clra
                    os9       F$Link
                    bcs       start1
                    ldd       OSName,u
                    bsr       wrname
                    ldd       InstallName,u
                    bsr       wrname
                    os9       F$UnLink
start1              puls      u
                    leax      DefTime,pcr
                    os9       F$STime
                    leax      ExecDir,pcr
                    lda       #EXEC.
                    os9       I$ChgDir
                    leax      DefDev,pcr
                    lda       #READ.
                    os9       I$ChgDir
                    leax      Shell,pcr
                    leau      Rc,pcr
                    ldy       #RcL
                    ldd       #$0100
                    os9       F$Fork
                    bcs       chain
                    os9       F$Wait
chain               leax      LgName,pcr
                    leau      LgPrm,pcr
                    ldy       #1
                    ldd       #$0100
                    os9       F$Fork
                    bcs       chain9
                    os9       F$Wait
                    bra       chain
chain9              ldx       #100
                    os9       F$Sleep
                    bra       chain

wrname              leax      d,u
                    pshs      x
                    ldy       #-1
wrname1             leay      1,y
                    tst       ,x+
                    bne       wrname1
                    puls      x
                    lda       #STDOUT
                    os9       I$Write
                    leax      DevNL,pcr
                    ldy       #1
                    os9       I$WritLn
                    rts

icpt                rti

                    emod
eom                 equ       *
                    end
