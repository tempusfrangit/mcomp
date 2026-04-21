#!/usr/bin/env bash
# Lint everything. Tools are opt-in - missing tools are reported and skipped.
#
# Coverage:
#   - ruff          → Python CLI (lib/mcomp.py)
#   - shellcheck    → bash files only (install.sh, fish/lib/bash-bridge.sh).
#                     shellcheck does NOT support fish, and its zsh support is
#                     too limited to be useful, so we don't run it on those.
#   - fish -n       → fish syntax check
#   - fish_indent -c→ fish formatting check
#   - zsh -n        → zsh syntax check (the closest thing to a zsh linter)
set -u

here=$(cd "$(dirname "$0")/.." && pwd)
cd "$here"

ok=1
section() { printf '\n==> %s\n' "$1"; }
missing() { printf '    skip: %s not installed\n' "$1"; }
fail()    { ok=0; printf '    FAIL: %s\n' "$1"; }
pass()    { printf '    ok: %s\n' "$1"; }

section "ruff (python)"
if command -v ruff >/dev/null; then
    if ruff check lib/mcomp.py; then pass "ruff check"; else fail "ruff check"; fi
    if ruff format --check lib/mcomp.py; then pass "ruff format"; else fail "ruff format"; fi
else
    missing ruff
fi

section "shellcheck (bash only)"
if command -v shellcheck >/dev/null; then
    for f in install.sh fish/lib/bash-bridge.sh; do
        if shellcheck "$f"; then pass "$f"; else fail "$f"; fi
    done
else
    missing shellcheck
fi

section "fish syntax + format"
if command -v fish >/dev/null; then
    for f in fish/install.fish fish/functions/*.fish fish/completions/*.fish; do
        if fish -n "$f" 2>/dev/null; then pass "fish -n $f"; else fail "fish -n $f"; fi
    done
    if command -v fish_indent >/dev/null; then
        for f in fish/functions/*.fish fish/completions/*.fish fish/install.fish; do
            if fish_indent --check "$f" >/dev/null 2>&1; then
                pass "fish_indent $f"
            else
                fail "fish_indent $f (run: fish_indent -w $f)"
            fi
        done
    else
        missing fish_indent
    fi
else
    missing fish
fi

section "zsh syntax"
if command -v zsh >/dev/null; then
    for f in zsh/install.zsh zsh/init.zsh zsh/functions/*; do
        if zsh -n "$f" 2>/dev/null; then pass "zsh -n $f"; else fail "zsh -n $f"; fi
    done
else
    missing zsh
fi

echo
if [ "$ok" -eq 1 ]; then
    echo "all lint checks passed"
    exit 0
else
    echo "lint failures above"
    exit 1
fi
