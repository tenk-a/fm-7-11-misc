********************************************************************
* SaveRom - Save the ROMs of a Fujitsu FM-11 (6809 mode) to a file
*
* Edt/Rev  YYYY/MM/DD  Modified by
* Comment
* ------------------------------------------------------------------
*   1      2026/10/22  NitrOS-9 FM-11 port
* Created.
*
*   saverom b file     boot ROM, 4096 bytes
*   saverom s file     sub system monitor ROM, 20480 bytes
*
* Boot ROM: it is visible at $5000-$5FFF while bit 0 of $FD93 is 0 (the
* system has set it to 1: RAM).  A page of 256 bytes at a time is copied
* to the buffer with the interrupts masked.  The program, its buffer and
* its stack must not be in $5000-$5FFF (checked).
*
* Sub ROM ($B000-$FFFF of the sub CPU): the sub monitor has the maintenance
* command of the FM-7 sub monitor (command $3F, the string "YAMAUCHI", then
* $91, source, destination, count and $90) that copies sub CPU memory to
* sub RAM: here 64 bytes to $9FC0, which is $FCC0 of the main CPU.  It is
* used 320 times.  The key polling of the console driver also talks to the
* sub CPU: the exchange runs with the interrupts masked.

                    nam       SaveRom
                    ttl       Save the FM-11 ROMs

                    ifp1
                    use       defsfile
                    endc

tylg                set       Prgrm+Objct
rev                 set       $00
atrv                set       ReEnt+rev
edition             set       1

RomSw               equ       $FD93               b0 = 1: boot ROM off (RAM)
Chunk               equ       $FCC0               the 64 bytes the sub CPU copies
SubTime             equ       $FFFF
SubOuter            equ       64

                    mod       eom,name,tylg,atrv,start,size

                    org       0
path                rmb       1
mode                rmb       1                   'B' or 'S'
src                 rmb       2                   sub ROM address
count               rmb       1                   sub ROM chunks in the buffer
bufptr              rmb       2
buf                 rmb       256
                    rmb       128                 stack
size                equ       .

name                fcs       /SaveRom/
                    fcb       edition

UseMsg              fcc       /Use: saverom b file  (boot ROM) or saverom s file  (sub ROM)/
                    fcb       C$CR
UseLen              equ       *-UseMsg
OvlMsg              fcc       /The program must not be in $5000-$5FFF/
                    fcb       C$CR
OvlLen              equ       *-OvlMsg
SubMsg              fcc       /The sub CPU does not answer/
                    fcb       C$CR
SubLen              equ       *-SubMsg

* maintenance command: copy 64 bytes of sub memory to the shared RAM
CmdTab              fcb       $3F,$59,$41,$4D,$41,$55,$43,$48,$49
                    fcb       $91
CmdSrc              fdb       $B000
                    fdb       $9FC0
                    fdb       $0040
                    fcb       $90
CmdLen              equ       *-CmdTab

start               lda       ,x+                 skip blanks
                    cmpa      #C$SPAC
                    beq       start
                    anda      #$DF                upper case
                    cmpa      #'B
                    beq       GotMode
                    cmpa      #'S
                    lbne      Usage
GotMode             sta       <mode
Blank               lda       ,x+
                    cmpa      #C$SPAC
                    beq       Blank
                    leax      -1,x                the file name
                    lda       ,x
                    cmpa      #C$CR
                    lbeq      Usage
                    lda       #WRITE.
                    ldb       #READ.+WRITE.+PREAD.
                    os9       I$Create
                    lbcs      Exit
                    sta       <path
                    lda       <mode
                    cmpa      #'B
                    bne       SubRom

* ---- boot ROM: 16 pages of 256 bytes
                    lbsr      Check               program, buffer and stack must be in RAM
                    lbcs      Ovl
                    ldx       #$5000
BootLp              pshs      x
                    leay      buf,u
                    pshs      cc
                    orcc      #IntMasks
                    clr       >RomSw              boot ROM on
                    clrb                          256 bytes
BootCp              lda       ,x+
                    sta       ,y+
                    decb
                    bne       BootCp
                    lda       #1
                    sta       >RomSw              boot ROM off
                    puls      cc
                    leax      buf,u
                    ldy       #256
                    lda       <path
                    os9       I$Write
                    puls      x
                    lbcs      Exit
                    leax      256,x
                    cmpx      #$6000
                    bne       BootLp
                    lbra      Done

* ---- sub ROM: 320 chunks of 64 bytes, a write of 256 bytes per 4 chunks
SubRom              ldd       #$B000
                    std       <src
                    clr       <count
                    leax      buf,u
                    stx       <bufptr
SubLp               lbsr      SubGet              chunk -> (bufptr)
                    lbcs      NoSub
                    ldd       <src
                    addd      #64
                    std       <src
                    inc       <count
                    lda       <count
                    cmpa      #4
                    bne       SubNext
                    clr       <count
                    leax      buf,u
                    stx       <bufptr
                    ldy       #256
                    lda       <path
                    os9       I$Write
                    lbcs      Exit
SubNext             ldd       <src
                    bne       SubLp               wraps to 0 after $FFC0
Done                lda       <path
                    os9       I$Close
                    clrb
Exit                os9       F$Exit

Usage               leax      UseMsg,pcr
                    ldy       #UseLen
                    bra       Print
Ovl                 leax      OvlMsg,pcr
                    ldy       #OvlLen
                    bra       Print
NoSub               leax      SubMsg,pcr
                    ldy       #SubLen
Print               lda       #1
                    os9       I$WritLn
                    ldb       #E$BPNam
                    bra       Exit

* the code, the buffer and the stack must not touch $5000-$5FFF
Check               leax      start,pcr
                    bsr       Chk1
                    bcs       ChkEnd
                    leax      eom,pcr
                    bsr       Chk1
                    bcs       ChkEnd
                    leax      buf,u
                    bsr       Chk1
                    bcs       ChkEnd
                    leax      buf+255,u
                    bsr       Chk1
                    bcs       ChkEnd
                    leax      ,s
Chk1                tfr       x,d
                    cmpa      #$50
                    blo       ChkOk
                    cmpa      #$5F
                    bhi       ChkOk
                    orcc      #Carry
                    rts
ChkOk               andcc     #^Carry
ChkEnd              rts

* Get 64 bytes of the sub ROM at <src into (bufptr) and advance bufptr.
* Exit: carry set if the sub CPU does not answer.
SubGet              pshs      cc,d,x,y,u
                    orcc      #IntMasks
                    ldy       #SubOuter
                    ldx       #SubTime
SG1                 tst       >SubCtl
                    bpl       SG2                 not busy
                    leax      -1,x
                    bne       SG1
                    ldx       #SubTime
                    leay      -1,y
                    bne       SG1
                    lbra      SGFail
SG2                 lda       #128
                    sta       >SubCtl             halt request
                    ldy       #SubOuter
                    ldx       #SubTime
SG3                 tst       >SubCtl
                    bmi       SG4                 halted
                    leax      -1,x
                    bne       SG3
                    ldx       #SubTime
                    leay      -1,y
                    bne       SG3
                    lbra      SGRel
SG4                 ldy       #SubRAM
                    clr       ,y+
                    clr       ,y+
                    leax      CmdTab,pcr
                    ldb       #CmdLen
SG5                 lda       ,x+
                    sta       ,y+
                    decb
                    bne       SG5
                    ldd       <src                patch the source address
                    std       >SubRAM+12
                    clr       >SubCtl             run: the sub CPU copies
                    ldy       #SubOuter
                    ldx       #SubTime
SG6                 tst       >SubCtl
                    bpl       SG7                 done
                    leax      -1,x
                    bne       SG6
                    ldx       #SubTime
                    leay      -1,y
                    bne       SG6
                    lbra      SGFail
SG7                 lda       #128
                    sta       >SubCtl
                    ldy       #SubOuter
                    ldx       #SubTime
SG8                 tst       >SubCtl
                    bmi       SG9                 halted
                    leax      -1,x
                    bne       SG8
                    ldx       #SubTime
                    leay      -1,y
                    bne       SG8
                    lbra      SGRel
SG9                 ldx       #Chunk
                    ldy       <bufptr
                    ldb       #64
SG10                lda       ,x+
                    sta       ,y+
                    decb
                    bne       SG10
                    sty       <bufptr
                    lda       #$80                acknowledge, and make what stays in the
                    sta       >SubRAM             shared RAM a PUT of 0 characters
                    lda       #SC.Put
                    sta       >SubRAM+2
                    clr       >SubRAM+3
                    clr       >SubCtl
                    puls      cc,d,x,y,u
                    andcc     #^Carry
                    rts
SGRel               clr       >SubCtl
SGFail              puls      cc,d,x,y,u
                    orcc      #Carry
                    rts

                    emod
eom                 equ       *
                    end
