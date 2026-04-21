#!/usr/bin/env bats
# Real-world pattern (helm, other Cobra-based tools): the generated fish
# completion script contains `complete --do-complete "<cmd> "` at source
# time, which forces fish to autoload completions for <cmd> - i.e. our stub -
# re-entrantly during the outer source. If __mcomp_load doesn't memoize
# before sourcing, this infinite-loops until fish hangs/dies.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null

    # A generator that emits a completion script which re-triggers autoload
    # for the same command at source time (exactly what helm does).
    cat > "$TMP/gen.sh" <<'GEN'
#!/usr/bin/env bash
cat <<'EOF'
if type -q "true"
    complete --do-complete "true " > /dev/null 2>&1
end
complete -c true -e
complete -c true -a 'reentrant-ok'
EOF
GEN
    chmod +x "$TMP/gen.sh"
}

teardown() {
    rm -rf "$TMP"
}

@test "fish: reentrant source during __mcomp_load does not hang" {
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add true -s native '$TMP/gen.sh'
    " >/dev/null

    # If recursion weren't memo-guarded, this would hang. Cap wall time.
    run timeout 10 fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        __mcomp_load true
        complete --do-complete 'true '
    "
    # timeout exits 124 on timeout; any non-0 here means hang or crash.
    [ "$status" -eq 0 ]
    [[ "$output" == *"reentrant-ok"* ]]
}
