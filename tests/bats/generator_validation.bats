#!/usr/bin/env bats
# Generators whose first token is not on PATH must: (1) warn at `mcomp add`
# time, and (2) fail silently at load time (no fish/zsh backtrace spam).

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

@test "fish: mcomp add warns when generator's first token is not on PATH" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add starship -s native 'completions {shell}'
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"not on PATH"* ]]
    [[ "$output" == *"mcomp add starship -s native 'starship completions"* ]]
}

@test "zsh: mcomp add warns when generator's first token is not on PATH" {
    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add starship -s native 'completions {shell}'
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"not on PATH"* ]]
}

@test "fish: __mcomp_gen_native exits 1 silently when head is missing" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        __mcomp_gen_native starship /tmp/mcomp-test-$$ 'nonexistent-foo-bar-baz fish'
    "
    [ "$status" -eq 1 ]
    # No fish backtrace, no "Unknown command" spam.
    [[ "$output" != *"Unknown command"* ]]
    [[ "$output" != *"backtrace"* ]]
}

@test "zsh: __mcomp_gen_native exits 1 silently when head is missing" {
    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        __mcomp_gen_native starship /tmp/mcomp-test-$$ 'nonexistent-foo-bar-baz zsh'
    "
    [ "$status" -eq 1 ]
    [[ "$output" != *"command not found"* ]]
}

@test "valid generator is accepted without warning" {
    # `true` is on PATH everywhere; use it as a stand-in generator command.
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add dummy -s native 'true --flag'
    "
    [ "$status" -eq 0 ]
    [[ "$output" != *"not on PATH"* ]]
}
