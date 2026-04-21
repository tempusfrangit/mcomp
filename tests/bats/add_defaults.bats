#!/usr/bin/env bats
# mcomp add: default strategy is native. Default generator is "<cmd> completion {shell}"
# (or "<cmd> completion bash" for bash-bridge; none for static).

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

_reg_json() { cat "$HOME/.config/mcomp/registry.json"; }

@test "fish: mcomp add <cmd> defaults to native + '<cmd> completion {shell}'" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add k9s
    "
    run _reg_json
    [[ "$output" == *'"k9s"'* ]]
    [[ "$output" == *'"strategy": "native"'* ]]
    [[ "$output" == *'"generator": "k9s completion {shell}"'* ]]
}

@test "zsh: mcomp add <cmd> defaults to native + '<cmd> completion {shell}'" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add k9s
    "
    run _reg_json
    [[ "$output" == *'"k9s"'* ]]
    [[ "$output" == *'"strategy": "native"'* ]]
    [[ "$output" == *'"generator": "k9s completion {shell}"'* ]]
}

@test "fish: -s and --strategy= are equivalent" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add helm -s native
        mcomp add kubectl --strategy=native
    "
    run _reg_json
    [[ "$output" == *'"helm"'* ]]
    [[ "$output" == *'"kubectl"'* ]]
    [[ "$output" == *'"helm completion {shell}"'* ]]
    [[ "$output" == *'"kubectl completion {shell}"'* ]]
}

@test "zsh: -s and --strategy= are equivalent" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add helm -s native
        mcomp add kubectl --strategy=native
    "
    run _reg_json
    [[ "$output" == *'"helm"'* ]]
    [[ "$output" == *'"kubectl"'* ]]
}

@test "fish: -s bash-bridge defaults generator to '<cmd> completion bash'" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add npm -s bash-bridge
    "
    run _reg_json
    [[ "$output" == *'"strategy": "bash-bridge"'* ]]
    [[ "$output" == *'"generator": "npm completion bash"'* ]]
}

@test "zsh: -s bash-bridge defaults generator to '<cmd> completion bash'" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add npm -s bash-bridge
    "
    run _reg_json
    [[ "$output" == *'"strategy": "bash-bridge"'* ]]
    [[ "$output" == *'"generator": "npm completion bash"'* ]]
}

@test "fish: -s static has no generator" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add terraform -s static
    "
    run _reg_json
    [[ "$output" == *'"strategy": "static"'* ]]
    # static entries should not carry a generator key
    [[ "$output" != *'"generator": "terraform'* ]]
}

@test "zsh: -s static has no generator" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add terraform -s static
    "
    run _reg_json
    [[ "$output" == *'"strategy": "static"'* ]]
    [[ "$output" != *'"generator": "terraform'* ]]
}

@test "fish: explicit generator overrides the default" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add k9s 'k9s gen-fish'
    "
    run _reg_json
    [[ "$output" == *'"generator": "k9s gen-fish"'* ]]
}

@test "zsh: explicit generator overrides the default" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add k9s 'k9s gen-fish'
    "
    run _reg_json
    [[ "$output" == *'"generator": "k9s gen-fish"'* ]]
}
