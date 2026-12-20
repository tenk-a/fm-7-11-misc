# unixtools

OS-9 用の UNIX 風シェル `sh` と UNIX のコマンド。

```
basename cat chmod chown clear cmp cp cut date df diff dirname du echo env
false find grep head hexdump id kill ln login ls man mkdir more mv od printf
ps pwd rm rmdir sed sh sleep sort stty tail tee test touch tr true uname
uniq wc which whoami xargs
```

使い方は `man 名前`。

`sh` では、パイプ、リダイレクト、変数、`$(..)`、`*` `?` `[..]`、
`if` `for` `while` `until` `case`、関数が使える。

`/dd` と `/pipe` の装置が要る。`/dev/null` を使うには `/nil` も要る。
Level 1 では `ps` は使えず、`login` しても利用者番号は変わらない。

## パス名

小文字で始まるパスは起動したドライブの中、大文字で始まるパスは装置になる。

```
/bin/ls      /dd/bin/ls
/D1/x        装置 /D1 の x
/dev/d1      装置 /d1
```

OS-9 のコマンドには `/dd/bin/ls` のように書いて渡す。

## 行末

行末は LF で書く。読むときは CR や CR LF でもよい。
OS-9 のコマンドに渡すファイルは `tr` で CR にする。

```
$ tr '\n' '\r' < /etc/rc > /tmp/rc
```

## UNIX との違い

- 許可は持ち主と公開の 2 組。グループとその他は同じになる。
- ファイル名は 29 字まで。大文字と小文字は区別しない。漢字は使えない。
- 書き込みの許可の無いファイルは消せない。
- 別のドライブへの `mv` はできない。`cp` して `rm` する。
- コマンドに渡る環境変数は `PATH` だけ。引数は 64 個まで。

## ライセンス

zlib License。Copyright (C) 2026 9dOS Project。
