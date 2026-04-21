#!/usr/bin/env bats
# mcomp list -v / --verbose shows the currently-active resolved binary,
# the cache key, the cache file path, and hit/miss.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

@test "fish: list -v shows active path, key, and cache file" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add true
    " >/dev/null

    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp list -v
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"strategy:"* ]]
    [[ "$output" == *"active:"* ]]
    [[ "$output" == *"key:"* ]]
    [[ "$output" == *"cache:"* ]]
    [[ "$output" == *"(miss)"* || "$output" == *"(hit)"* ]]
}

@test "zsh: list -v shows active path, key, and cache file" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add true
    " >/dev/null

    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp list --verbose
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"strategy:"* ]]
    [[ "$output" == *"active:"* ]]
    [[ "$output" == *"key:"* ]]
    [[ "$output" == *"cache:"* ]]
}

@test "fish: list -v marks a cache hit after generation" {
    # Use 'true' (real binary so __mcomp_load can compute a cache key) with a
    # trivial generator that emits a harmless fish snippet.
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add true -s native 'printf \"complete -c true -a ok\"'
    " >/dev/null

    # Warm the cache.
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        __mcomp_load true
    " >/dev/null

    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp list -v
    "
    [[ "$output" == *"(hit)"* ]]
}

@test "fish: list with no -v remains tabular" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add helm
    " >/dev/null

    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp list
    "
    [[ "$output" == *"COMMAND"* ]]
    [[ "$output" == *"STRATEGY"* ]]
    [[ "$output" != *"active:"* ]]
}

@test "fish: list rejects unknown args" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp list --wat
    "
    [ "$status" -ne 0 ]
}
