#!/usr/bin/env bats
# mcomp rm must fail on unknown commands. mcomp clear must wipe both shells.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

@test "fish: mcomp rm on unknown command exits non-zero" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp rm nope
    "
    [ "$status" -ne 0 ]
    [[ "$output" == *"not registered"* ]]
}

@test "zsh: mcomp rm on unknown command exits non-zero" {
    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp rm nope
    "
    [ "$status" -ne 0 ]
    [[ "$output" == *"not registered"* ]]
}

@test "fish: mcomp clear wipes both fish AND zsh caches" {
    mkdir -p "$HOME/.cache/mcomp/fish/kubectl" "$HOME/.cache/mcomp/zsh/kubectl"
    touch "$HOME/.cache/mcomp/fish/kubectl/x.fish" "$HOME/.cache/mcomp/zsh/kubectl/x.zsh"

    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp clear
    "
    [ ! -f "$HOME/.cache/mcomp/fish/kubectl/x.fish" ]
    [ ! -f "$HOME/.cache/mcomp/zsh/kubectl/x.zsh" ]
}

@test "zsh: mcomp clear wipes both fish AND zsh caches" {
    mkdir -p "$HOME/.cache/mcomp/fish/helm" "$HOME/.cache/mcomp/zsh/helm"
    touch "$HOME/.cache/mcomp/fish/helm/x.fish" "$HOME/.cache/mcomp/zsh/helm/x.zsh"

    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp clear
    "
    [ ! -f "$HOME/.cache/mcomp/fish/helm/x.fish" ]
    [ ! -f "$HOME/.cache/mcomp/zsh/helm/x.zsh" ]
}

@test "mcomp clear <cmd> wipes that command in both shells" {
    mkdir -p "$HOME/.cache/mcomp/fish/gh" "$HOME/.cache/mcomp/zsh/gh"
    mkdir -p "$HOME/.cache/mcomp/fish/other" "$HOME/.cache/mcomp/zsh/other"
    touch "$HOME/.cache/mcomp/fish/gh/x" "$HOME/.cache/mcomp/zsh/gh/x"
    touch "$HOME/.cache/mcomp/fish/other/x" "$HOME/.cache/mcomp/zsh/other/x"

    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp clear gh
    "
    [ ! -d "$HOME/.cache/mcomp/fish/gh" ]
    [ ! -d "$HOME/.cache/mcomp/zsh/gh" ]
    [ -f "$HOME/.cache/mcomp/fish/other/x" ]
    [ -f "$HOME/.cache/mcomp/zsh/other/x" ]
}
