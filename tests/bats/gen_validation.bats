#!/usr/bin/env bats
# Generators that emit broken or empty output MUST NOT poison the cache.
# Real example: lefthook's `completion fish` (urfave/cli) leaks `%!(X)` tokens
# that fish can't parse, and the bad cache would spam every shell startup.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

@test "fish: generator emitting broken fish does not populate the cache" {
    # Generator writes a line that fish cannot parse.
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add true -s native 'printf \"function __%%!_(broken)foo\nend\"'
    " >/dev/null

    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        __mcomp_load true
    "
    [ "$status" -eq 0 ]
    # Cache directory should be empty (no file promoted).
    [ -z "$(ls -A $HOME/.cache/mcomp/fish/true 2>/dev/null || true)" ]
}

@test "zsh: generator emitting broken zsh does not populate the cache" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add true -s native 'printf \"if then broken\"'
    " >/dev/null

    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        __mcomp_load true
    "
    [ "$status" -eq 0 ]
    [ -z "$(ls -A $HOME/.cache/mcomp/zsh/true 2>/dev/null || true)" ]
}

@test "fish: generator emitting empty output does not populate the cache" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add true -s native 'true'
    " >/dev/null

    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        __mcomp_load true
    "
    [ "$status" -eq 0 ]
    [ -z "$(ls -A $HOME/.cache/mcomp/fish/true 2>/dev/null || true)" ]
}

@test "fish: a valid generator still populates the cache" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add true -s native 'printf \"complete -c true -a ok\n\"'
    " >/dev/null

    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        __mcomp_load true
    " >/dev/null

    [ -n "$(ls -A $HOME/.cache/mcomp/fish/true 2>/dev/null)" ]
}
