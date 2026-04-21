#!/usr/bin/env bats
# mcomp add/rm from one shell MUST update stubs for every installed shell.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

@test "mcomp add from fish writes BOTH fish and zsh stubs" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add kubectl native 'kubectl completion {shell}'
    "
    [ -f "$HOME/.config/fish/completions/kubectl.fish" ]
    [ -f "$HOME/.config/mcomp/zsh/completions/_kubectl" ]
    grep -q compdef "$HOME/.config/mcomp/zsh/completions/_kubectl"
}

@test "mcomp add from zsh writes BOTH fish and zsh stubs" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add helm native 'helm completion {shell}'
    "
    [ -f "$HOME/.config/fish/completions/helm.fish" ]
    [ -f "$HOME/.config/mcomp/zsh/completions/_helm" ]
}

@test "mcomp rm from fish removes stubs and caches in BOTH shells" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add kubectl native 'kubectl completion {shell}'
    "
    mkdir -p "$HOME/.cache/mcomp/fish/kubectl" "$HOME/.cache/mcomp/zsh/kubectl"
    touch "$HOME/.cache/mcomp/fish/kubectl/x.fish" "$HOME/.cache/mcomp/zsh/kubectl/x.zsh"

    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp rm kubectl
    "
    [ ! -f "$HOME/.config/fish/completions/kubectl.fish" ]
    [ ! -f "$HOME/.config/mcomp/zsh/completions/_kubectl" ]
    [ ! -d "$HOME/.cache/mcomp/fish/kubectl" ]
    [ ! -d "$HOME/.cache/mcomp/zsh/kubectl" ]
}

@test "mcomp rm from zsh removes stubs and caches in BOTH shells" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add helm native 'helm completion {shell}'
    "
    mkdir -p "$HOME/.cache/mcomp/fish/helm" "$HOME/.cache/mcomp/zsh/helm"
    touch "$HOME/.cache/mcomp/fish/helm/x.fish" "$HOME/.cache/mcomp/zsh/helm/x.zsh"

    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp rm helm
    "
    [ ! -f "$HOME/.config/fish/completions/helm.fish" ]
    [ ! -f "$HOME/.config/mcomp/zsh/completions/_helm" ]
    [ ! -d "$HOME/.cache/mcomp/fish/helm" ]
    [ ! -d "$HOME/.cache/mcomp/zsh/helm" ]
}
