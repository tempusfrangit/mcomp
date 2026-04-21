#!/usr/bin/env bats
# Uninstall removes managed files. Preserves user data unless --purge.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

@test "default uninstall removes managed files but keeps user data" {
    # Seed user data and a cached file.
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add kubectl native 'kubectl completion {shell}'
        mcomp config set sync.chezmoi true
    "
    mkdir -p "$HOME/.cache/mcomp/fish/kubectl"
    touch "$HOME/.cache/mcomp/fish/kubectl/x.fish"

    run "$REPO/uninstall.sh"
    [ "$status" -eq 0 ]

    # Managed files gone.
    [ ! -e "$HOME/.config/fish/conf.d/mcomp.fish" ]
    [ ! -e "$HOME/.config/fish/functions/mcomp.fish" ]
    [ ! -e "$HOME/.config/fish/completions/kubectl.fish" ]
    [ ! -d "$HOME/.config/mcomp/zsh" ]
    [ ! -d "$HOME/.config/mcomp/lib" ]
    [ ! -d "$HOME/.config/mcomp/state" ]

    # User data kept.
    [ -f "$HOME/.config/mcomp/registry.json" ]
    [ -f "$HOME/.config/mcomp/config.json" ]
    [ -f "$HOME/.cache/mcomp/fish/kubectl/x.fish" ]
}

@test "--purge also removes user data and cache" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add kubectl native 'kubectl completion {shell}'
    "
    mkdir -p "$HOME/.cache/mcomp/fish/kubectl"
    touch "$HOME/.cache/mcomp/fish/kubectl/x.fish"

    run "$REPO/uninstall.sh" --purge
    [ "$status" -eq 0 ]

    [ ! -e "$HOME/.config/mcomp" ]
    [ ! -e "$HOME/.cache/mcomp" ]
}

@test "zshrc block is removed by default" {
    # Install WITH zshrc modification.
    rm -rf "$HOME/.config/mcomp" "$HOME/.cache/mcomp"
    "$REPO/install.sh" >/dev/null
    grep -q 'mcomp(zsh) init' "$HOME/.zshrc"

    "$REPO/uninstall.sh" >/dev/null
    ! grep -q 'mcomp(zsh) init' "$HOME/.zshrc"
}

@test "--keep-zshrc preserves the block" {
    rm -rf "$HOME/.config/mcomp" "$HOME/.cache/mcomp"
    "$REPO/install.sh" >/dev/null
    grep -q 'mcomp(zsh) init' "$HOME/.zshrc"

    "$REPO/uninstall.sh" --keep-zshrc >/dev/null
    grep -q 'mcomp(zsh) init' "$HOME/.zshrc"
}

@test "uninstall is safe to run twice" {
    "$REPO/uninstall.sh" >/dev/null
    run "$REPO/uninstall.sh"
    [ "$status" -eq 0 ]
}
