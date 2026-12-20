* true: exit with status 0

                    use       unixtools.inc

edition             set       1

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    rmb       64
size                equ       .

name                fcs       /true/
                    fcb       edition

start               clrb
                    os9       F$Exit

                    emod
eom                 equ       *
                    end
