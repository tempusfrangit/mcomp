#!/usr/bin/env bats
# fish's bash bridge must tokenize quoted commandlines correctly.
# Repro for the word-splitting fix: cmd --name "two words" <TAB>
# must see COMP_WORDS containing exactly `two words` as one token.

setup() {
    TMP=$(mktemp -d)
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    BRIDGE=$REPO/fish/lib/bash-bridge.sh

    # Bash completion script: stash the COMP_WORDS we were handed into a file,
    # then no-op (empty COMPREPLY is fine — the test reads the stash).
    cat >"$TMP/spy.bash" <<EOF
_spy() {
    printf '%s\n' "\${COMP_WORDS[@]}" > "$TMP/words.out"
    COMPREPLY=()
}
complete -F _spy spy
EOF
}

teardown() {
    rm -rf "$TMP"
}

@test "bash-bridge preserves quoted multi-word arguments" {
    bash "$BRIDGE" query spy "$TMP/spy.bash" 'spy --name "two words" '
    run cat "$TMP/words.out"
    [ "$status" -eq 0 ]

    # Expected tokens: spy | --name | two words | <empty trailing>
    [ "${lines[0]}" = "spy" ]
    [ "${lines[1]}" = "--name" ]
    [ "${lines[2]}" = "two words" ]
}

@test "bash-bridge preserves single-quoted arguments" {
    bash "$BRIDGE" query spy "$TMP/spy.bash" "spy --name 'a b c' "
    run cat "$TMP/words.out"
    [ "${lines[2]}" = "a b c" ]
}

@test "bash-bridge falls back on unbalanced quotes without crashing" {
    # Mid-edit state: dangling quote. Must not error out.
    run bash "$BRIDGE" query spy "$TMP/spy.bash" 'spy "abc'
    [ "$status" -eq 0 ]
}
