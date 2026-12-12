/* sysmain.c: SYS.EXE entry (sys.c does the work) */
#include "dsk.h"

int main(int argc, char **argv)
{
    return sys_run(argc, argv);
}
