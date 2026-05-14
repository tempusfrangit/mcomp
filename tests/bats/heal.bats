#!/usr/bin/env bats
# __mcomp_heal: registered commands whose stub file is missing on disk get
# their stub recreated (and sourced) on shell startup, so the user doesn't
# need to reopen the shell after a stub goes missing.
#
# Common cause: `mcomp add` from one shell when the sibling shell's
# completions dir didn't exist yet — register skipped the cross-shell stub.
# Less common: dotfiles sync (chezmoi) removed it.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

@test "fish: __mcomp_heal recreates a deleted stub and reports it" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add stern
    " >/dev/null

    # Simulate the stub going missing.
    rm -f "$HOME/.config/fish/completions/stern.fish"
    [ ! -f "$HOME/.config/fish/completions/stern.fish" ]

    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"healed missing stub(s): stern"* ]]
    [ -f "$HOME/.config/fish/completions/stern.fish" ]
}

@test "fish: __mcomp_heal is silent when all stubs are present" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add stern
    " >/dev/null

    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
    "
    [ "$status" -eq 0 ]
    [[ "$output" != *"healed"* ]]
}

@test "fish: conf.d installs the PATH-change event handler" {
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        functions -q __mcomp_on_path; and echo HANDLER_OK
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"HANDLER_OK"* ]]
}

@test "fish: PATH change re-enters __mcomp_load for loaded commands" {
    # Drop a marker file via a stand-in __mcomp_load that records its calls.
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish

        function __mcomp_load
            echo \"called: \$argv[1]\" >>$TMP/load.log
        end
        set -g __mcomp_loaded_cmds dummy
        set -gx PATH /usr/bin /bin
        set -gx PATH /tmp /usr/bin /bin
    " >/dev/null

    [ -f "$TMP/load.log" ]
    grep -q "called: dummy" "$TMP/load.log"
}

@test "zsh: __mcomp_heal recreates a deleted stub and reports it" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add stern
    " >/dev/null

    rm -f "$HOME/.config/mcomp/zsh/completions/_stern"
    [ ! -f "$HOME/.config/mcomp/zsh/completions/_stern" ]

    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"healed missing stub(s): stern"* ]]
    [ -f "$HOME/.config/mcomp/zsh/completions/_stern" ]
}

@test "zsh: __mcomp_heal is silent when all stubs are present" {
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add stern
    " >/dev/null

    run zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
    "
    [ "$status" -eq 0 ]
    [[ "$output" != *"healed"* ]]
}

@test "fix the stern scenario end-to-end: zsh adds, fish heals on startup" {
    # `mcomp add` from zsh writes both stubs IF fish's completions dir
    # exists. Simulate the bug where it doesn't yet exist: rm the dir, then
    # re-create it bare (no stubs) before `add`.
    rm -rf "$HOME/.config/fish/completions"
    zsh -c "
        source $HOME/.config/mcomp/zsh/init.zsh
        mcomp add stern
    " >/dev/null

    # Fish dir absent: zsh side's cross-shell write was skipped.
    [ ! -e "$HOME/.config/fish/completions/stern.fish" ]

    # User opens fish later; the dir gets created by some other mechanism
    # (e.g. fish itself). Now heal should fill in the missing stub.
    mkdir -p "$HOME/.config/fish/completions"
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"healed missing stub(s): stern"* ]]
    [ -f "$HOME/.config/fish/completions/stern.fish" ]
}
