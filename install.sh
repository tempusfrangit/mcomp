#!/usr/bin/env bash
# mcomp one-shot installer. Detects available shells and installs for each.
# Always runs installers through their native shell (fish → fish, zsh → zsh).
set -eu

here=$(cd "$(dirname "$0")" && pwd)

do_fish=auto
do_zsh=auto
zsh_flags=()

usage() {
    cat <<EOF
usage: install.sh [--fish|--no-fish] [--zsh|--no-zsh] [--no-zshrc]

Installs mcomp for every detected shell. By default, installs for any shell
that is available on PATH; use --no-fish or --no-zsh to skip explicitly.

  --fish          force fish install (fails if fish not found)
  --no-fish       skip fish
  --zsh           force zsh install (fails if zsh not found)
  --no-zsh        skip zsh
  --no-zshrc      don't touch ~/.zshrc (zsh install will print instructions)
EOF
}

for a in "$@"; do
    case $a in
        --fish)     do_fish=1 ;;
        --no-fish)  do_fish=0 ;;
        --zsh)      do_zsh=1 ;;
        --no-zsh)   do_zsh=0 ;;
        --no-zshrc) zsh_flags+=(--no-zshrc) ;;
        --help|-h)  usage; exit 0 ;;
        *)          echo "unknown arg: $a" >&2; usage >&2; exit 2 ;;
    esac
done

have() { command -v "$1" >/dev/null 2>&1; }
require_python() {
    if ! have python3; then
        echo "mcomp: python3 required on PATH." >&2
        exit 1
    fi
}

# Resolve auto → 1/0 based on availability.
case $do_fish in auto) have fish && do_fish=1 || do_fish=0 ;; esac
case $do_zsh  in auto) have zsh  && do_zsh=1  || do_zsh=0  ;; esac

if [[ $do_fish = 0 && $do_zsh = 0 ]]; then
    echo "mcomp: neither fish nor zsh found (or both skipped). Nothing to install." >&2
    exit 1
fi

require_python

if [[ $do_fish = 1 ]]; then
    if ! have fish; then
        echo "mcomp: --fish requested but 'fish' is not on PATH." >&2
        exit 1
    fi
    echo "==> fish"
    fish "$here/fish/install.fish"
    echo
fi

if [[ $do_zsh = 1 ]]; then
    if ! have zsh; then
        echo "mcomp: --zsh requested but 'zsh' is not on PATH." >&2
        exit 1
    fi
    echo "==> zsh"
    # macOS bash 3.2 trips on ${arr[@]} when the array is empty under `set -u`.
    zsh "$here/zsh/install.zsh" ${zsh_flags[@]+"${zsh_flags[@]}"}
    echo
fi

echo "mcomp install complete. Open a new shell, then try: mcomp help"
