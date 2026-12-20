* env: write the environment

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/bufs.asm
                    rmb       100
size                equ       .

name                fcs       /env/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm

main                ldx       <envp
                    beq       main9
main1               tst       ,x
                    beq       main9
                    lbsr      puts
                    lbsr      putnl
                    bra       main1
main9               clrb
                    rts

                    emod
eom                 equ       *
                    end
