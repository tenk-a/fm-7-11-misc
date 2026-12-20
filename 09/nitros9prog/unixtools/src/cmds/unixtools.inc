* unixtools.inc: the common definitions of the unix tools

                    ifndef    UNIXTOOLS.INC
UNIXTOOLS.INC       set       1

                    pragma    condundefzero

                    ifndef    Level
Level               set       2
                    endc

                    use       os9.d
                    use       scf.d
                    use       rbf.d

* the line end inside the commands, in files and in pipes
NL                  equ       C$LF

STDIN               equ       0
STDOUT              equ       1
STDERR              equ       2

PATHMAX             equ       128

EXIT_OK             equ       0
EXIT_FAIL           equ       1

UT_TYLG             equ       Prgrm+Objct
UT_ATRV             equ       ReEnt+1

                    endc
