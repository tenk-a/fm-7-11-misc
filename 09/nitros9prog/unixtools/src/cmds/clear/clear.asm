* clear: clear the terminal screen (form feed)

                    use       unixtools.inc

edition             set       1

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    rmb       64
size                equ       .

name                fcs       /clear/
                    fcb       edition

ff                  fcb       $0C

start               leax      ff,pcr
                    ldy       #1
                    lda       #STDOUT
                    os9       I$Write
                    clrb
                    os9       F$Exit

                    emod
eom                 equ       *
                    end
