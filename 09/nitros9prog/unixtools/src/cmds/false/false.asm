* false: exit with status 1

                    use       unixtools.inc

edition             set       1

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    rmb       64
size                equ       .

name                fcs       /false/
                    fcb       edition

start               ldb       #EXIT_FAIL
                    os9       F$Exit

                    emod
eom                 equ       *
                    end
