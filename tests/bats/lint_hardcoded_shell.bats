#!/usr/bin/env bats
# `mcomp add` warns when a native generator hardcodes `fish`/`zsh`/`bash`
# instead of `{shell}`. The hardcoded form works for the shell that ran the
# add command but produces invalid completions for the sibling shell.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

@test "fish: native generator hardcoding 'fish' triggers a warning" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add stern 'stern completion fish'
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"'fish' is hardcoded"* ]]
    [[ "$output" == *"use '{shell}'"* ]]
}

@test "fish: native generator hardcoding 'zsh' triggers a warning" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add stern 'stern completion zsh'
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"'zsh' is hardcoded"* ]]
}

@test "fish: native generator hardcoding 'bash' triggers a warning" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add stern -s native 'stern completion bash'
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"'bash' is hardcoded"* ]]
}

@test "fish: bash-bridge is exempt (bash is correct by design)" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add npm -s bash-bridge
    "
    [ "$status" -eq 0 ]
    [[ "$output" != *"hardcoded"* ]]
}

@test "fish: '{shell}' generator does not warn" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add kubectl
    "
    [ "$status" -eq 0 ]
    [[ "$output" != *"hardcoded"* ]]
}

@test "zsh: native generator hardcoding 'fish' triggers a warning" {
    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add stern 'stern completion fish'
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"'fish' is hardcoded"* ]]
    [[ "$output" == *"use '{shell}'"* ]]
}

@test "zsh: native generator hardcoding 'zsh' triggers a warning" {
    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add stern 'stern completion zsh'
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"'zsh' is hardcoded"* ]]
}

@test "zsh: bash-bridge is exempt" {
    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add npm -s bash-bridge
    "
    [ "$status" -eq 0 ]
    [[ "$output" != *"hardcoded"* ]]
}

@test "zsh: '{shell}' generator does not warn" {
    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add kubectl
    "
    [ "$status" -eq 0 ]
    [[ "$output" != *"hardcoded"* ]]
}
