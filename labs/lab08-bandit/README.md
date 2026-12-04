# Lab 8 — Bandit 0–12

Pair: Nursapa Tolganai          Driver first half: Nursapa Tolganai
Machine: Ubuntu VM (VMware) `lab01` for the levels; Windows laptop with Git Bash for the script
Passwords are kept in a file outside the repository and are not published anywhere in it.

## Levels

| Level | Command | Reasoning |
|-------|---------|-----------|
| 0 | `ssh bandit0@bandit.labs.overthewire.org -p 2220`, then `ls`, `cat readme` | The server listens on 2220, not the default 22, so the port has to be given with -p; `ls` showed the `readme` file and `cat` printed it. |
| 1 | `cat ./-` | A bare `-` means "read standard input" to cat, so it just waited; `./-` is a path, which can only mean a file in the current directory. |
| 2 | `cat ./--spaces\ in\ this\ filename--` | The name has spaces (the shell would split it into four words) and starts with `--` (cat would take it for an option); `\ ` keeps each space inside one word and `./` makes it a path. I let Tab completion write the escapes. |
| 3 | `cd inhere`, `ls -a`, `cat ...Hiding-From-You` | A name starting with a dot is hidden from plain `ls`; `ls -a` lists dotfiles too, so the hidden file showed up in `inhere`. |
| 4 | `cd inhere`, `file ./*`, `cat ./-file07` | The file names say nothing about the content, so I asked `file` to inspect all ten at once; only one was plain `ASCII text`, the others were `data` or non-ISO text. `./` is needed because the names start with `-`. |
| 5 | `cd inhere`, `find . -size 1033c`, `find . -size 1033c ! -executable`, `cat ./maybehere07/.file2` | There are many directories, so instead of opening them I described the file: `1033c` means exactly 1033 bytes (`c` = bytes) and `! -executable` excludes executable files; `find` walks all subdirectories itself and returned one hidden file. |
| 6 | `find / -user bandit7 -group bandit6 -size 33c 2>/dev/null`, then `cat /var/lib/dpkg/info/bandit7.password` | `find /` searches the whole server by owner, group and size; without `-group bandit6` it returned two files, with all three conditions only one is left. `2>/dev/null` discards the "Permission denied" errors (stderr) so they do not hide the result. |
| 7 | `grep millionth data.txt` | `data.txt` is far too long to read by eye; `grep` prints only the lines that contain the word, and the password stands next to it. |
| 8 | `sort data.txt \| uniq -u` | `uniq` only notices repeats on neighbouring lines, so `sort` first puts equal lines next to each other; `-u` (from `man uniq`) keeps only the lines that occur exactly once. |
| 9 | `strings data.txt \| grep ==` | `data.txt` is mostly binary, so `cat` would flood the terminal; `strings` extracts only the readable text and `grep ==` keeps the lines where equals signs come in a row. |
| 10 | `base64 -d data.txt` | The file is base64, which is a way of writing any data with plain characters, not encryption; `-d` (decode, from `man base64`) turns it back into the original text. |
| 11 | `cat data.txt \| tr 'A-Za-z' 'N-ZA-Mn-za-m'` | The text is ROT13 (every letter moved 13 places); `tr` replaces each letter of the first set with the letter at the same position of the second set, which is the alphabet shifted by 13, and a shift of 13 undoes itself. |
| 12 | `cd "$(mktemp -d)"`, `cp ~/data.txt .`, `xxd -r data.txt > data`, then repeat `file` / `mv` / `gzip -d` / `bzip2 -d` / `tar xf` | The home directory is read-only, so I worked in my own `mktemp -d` folder. `xxd -r` turns the hex dump back into a real file. After each step I ran `file`, because the type comes from the content and not from the name: gzip, bzip2, gzip, tar, tar, bzip2, tar, gzip, 8 unpackings in total, until `file` said `ASCII text`. gzip and bzip2 need the right extension, so I used `mv` to `.gz` / `.bz2` first; `tar xf` creates a new file next to the old one. |

## Script

`scripts/bandit.sh <level>` connects to `bandit<level>@bandit.labs.overthewire.org` on port 2220.

- the level number comes from `$1`, it is not written into the script;
- no argument (or more than one): usage message on stderr and exit code 1;
- not a number (`abc`, `5x`): error message on stderr and exit code 1. The test `^[0-9]+$` has both anchors, so `5x` is refused;
- every variable is in double quotes; the password is typed at the ssh prompt, nothing is stored in the file and `sshpass` is not used;
- ShellCheck (shellcheck.net): "No issues detected!", no `# shellcheck disable`.

## What did not work the first time

- **Level 1/2:** `cat -` hung waiting for input and `cat --spaces in this filename--` complained about an unknown option. The shell and cat do not see a name, they see words and options; `./` and `\ ` fixed both.
- **Level 6:** my first `find` had no `-group bandit6`, so it returned two paths. Adding the third condition left one.
- **Level 8:** I typed the next password by hand from a screenshot and lost a character, so ssh said `Permission denied`. A password has to be copied, not retyped (`l`, `I`, `1`, `O`, `0` look alike), and I re-read it from the server.
- **Levels 6 and 8:** I typed `ssh bandit...` while still logged in to Bandit, so it asked about a fingerprint for `127.0.0.1`. The next level has to be opened from my own machine after `exit`.
- **Editor vs terminal:** I pasted the script into the terminal instead of the file (`>>` prompts), and Ctrl+S in a terminal starts a history search instead of saving.
- **ShellCheck:** my first attempt to open shellcheck.net had a trailing dot in the address (`shellcheck.net.`) and returned "Misdirected Request"; without the dot it worked. ShellCheck is not installed in Git Bash, so I used the website.

## Evidence

- [evidence/script-run-no-argument.txt](evidence/script-run-no-argument.txt) — the refusal: usage message and `exit code: 1`
- [evidence/script-run-level-5.txt](evidence/script-run-level-5.txt) — a real connection through the script (`whoami`, `pwd`, `ls -la`, `exit`); `script` is not available in Git Bash, so the terminal output was copied into the file, no password printed
- [evidence/shellcheck-clean.txt](evidence/shellcheck-clean.txt) — ShellCheck result: "No issues detected!"
