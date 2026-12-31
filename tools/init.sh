#!/bin/sh
# init.sh: copy the host tools (Linux, macOS, Windows) in tools/*/bin into cmds/ of the root
cd "$(dirname "$0")" || exit 1
mkdir -p ../cmds
n=0
got=" "
for f in */bin/* */bin/HOST/* */bin/LINUX/*; do
    [ -f "$f" ] || continue
    case $f in bin/*|DrivewireBoisy/*|d77img/*|mkdwdisk/*|msdosImg2file/*|basicImg2file/*|os9img2file/*) continue ;; esac
    name=${f##*/}
    case $name in *test|*test.exe) continue ;; esac
    case $name in *.ini)
        if [ ! -f "../cmds/$name" ] || [ "$f" -nt "../cmds/$name" ]; then
            cp -p "$f" ../cmds/ || exit 1
            echo "$f"
        fi
        continue ;;
    esac
    m=$(od -An -tx1 -N4 "$f" | tr -d ' \n')
    case $m in
    7f454c46|cffaedfe|cefaedfe|feedfacf|feedface|cafebabe) ;;
    4d5a*)
        o=$(od -An -tu4 -j60 -N4 "$f" | tr -d ' \n')
        [ -n "$o" ] || continue
        s=$(od -An -tx1 -j"$o" -N4 "$f" 2>/dev/null | tr -d ' \n')
        [ "$s" = 50450000 ] || continue
        ;;
    *) continue ;;
    esac
    case $got in *" $name "*) echo "init.sh: $f: $name already taken" >&2; continue ;; esac
    got="$got$name "
    cp -p "$f" ../cmds/ || exit 1
    echo "$f"
    n=$((n + 1))
done
echo "$n tools -> cmds"
