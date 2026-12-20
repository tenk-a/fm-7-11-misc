* bufs.asm: the buffers of the libraries

                    ifdef     ARGMAX
argv                rmb       2*(ARGMAX+1)
                    endc
                    ifdef     OUTSZ
outbuf              rmb       OUTSZ
                    endc
                    ifdef     INSZ
inbuf               rmb       INSZ
                    endc
                    ifdef     EBSZ
errbuf              rmb       EBSZ
                    endc
                    ifdef     NUMSZ
numbuf              rmb       NUMSZ
                    endc
                    ifdef     LINKV
lkent               rmb       DIR.SZ
lkdev               rmb       36
                    endc
