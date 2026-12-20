* dir.asm: reading directories

readdir             pshs      d,x,y
rd1                 ldx       2,s
                    lda       ,s
                    ldy       #DIR.SZ
                    os9       I$Read
                    bcs       rd.err
                    tst       ,x
                    beq       rd1
                    ldd       DIR.FD+1,x
                    std       DE.LSN+1,x
                    lda       DIR.FD,x
                    sta       DE.LSN,x
                    lbsr      nmtrim
                    puls      d,x,y,pc
rd.err              stb       1,s
                    puls      d,x,y,pc

                    use       lib/name.asm
