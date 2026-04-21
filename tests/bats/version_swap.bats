#!/usr/bin/env bats
# When `mise which <cmd>` points at a different binary mid-session, fish must
# re-source the correct cached completions. Without the PWD handler, fish
# would keep the first-loaded `complete -c <cmd>` definitions forever.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    "$REPO/install.sh" --no-zshrc >/dev/null

    # Two fake binaries + a fake `mise` that switches between them.
    mkdir -p "$TMP/bin" "$TMP/v1/bin" "$TMP/v2/bin"
    printf '#!/usr/bin/env bash\n:\n' > "$TMP/v1/bin/demotool"
    printf '#!/usr/bin/env bash\n:\n' > "$TMP/v2/bin/demotool"
    chmod +x "$TMP/v1/bin/demotool" "$TMP/v2/bin/demotool"
    cat > "$TMP/bin/mise" <<'EOF'
#!/usr/bin/env bash
[ "$1" = which ] && [ "$2" = demotool ] && echo "$MISE_ACTIVE_PATH"
EOF
    chmod +x "$TMP/bin/mise"
    ln -s "$TMP/v1/bin/demotool" "$TMP/bin/demotool"

    # Two version-specific cache files pre-seeded: v1 completes with "v1-only",
    # v2 completes with "v2-only". We register the command with a no-op
    # generator so that only these pre-seeded caches are ever sourced.
    fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        mcomp add demotool -s native true
    " >/dev/null
}

teardown() {
    rm -rf "$TMP"
}

@test "fish: PWD change swaps in the new version's cached completions" {
    # Compute both keys.
    k1=$(
        fish -c "
            set fish_function_path $HOME/.config/fish/functions \$fish_function_path
            source $HOME/.config/fish/conf.d/mcomp.fish
            set -gx PATH $TMP/bin \$PATH
            set -gx MISE_ACTIVE_PATH $TMP/v1/bin/demotool
            __mcomp_cache_key demotool
        "
    )
    k2=$(
        fish -c "
            set fish_function_path $HOME/.config/fish/functions \$fish_function_path
            source $HOME/.config/fish/conf.d/mcomp.fish
            set -gx PATH $TMP/bin \$PATH
            set -gx MISE_ACTIVE_PATH $TMP/v2/bin/demotool
            __mcomp_cache_key demotool
        "
    )
    [ -n "$k1" ] && [ -n "$k2" ] && [ "$k1" != "$k2" ]

    mkdir -p "$TMP/.cache/mcomp/fish/demotool"
    printf 'complete -c demotool -a v1-only\n' > "$TMP/.cache/mcomp/fish/demotool/$k1.fish"
    printf 'complete -c demotool -a v2-only\n' > "$TMP/.cache/mcomp/fish/demotool/$k2.fish"

    # Single fish session: start on v1, load, cd (triggers PWD handler) to v2, verify swap.
    run fish -c "
        set fish_function_path $HOME/.config/fish/functions \$fish_function_path
        source $HOME/.config/fish/conf.d/mcomp.fish
        set -gx PATH $TMP/bin \$PATH
        set -gx MISE_ACTIVE_PATH $TMP/v1/bin/demotool

        __mcomp_load demotool

        # Snapshot completions on v1.
        set -l v1_completions (complete --do-complete='demotool ')
        echo 'v1='\$v1_completions

        # Simulate entering a repo with a different mise version.
        set -gx MISE_ACTIVE_PATH $TMP/v2/bin/demotool
        cd $TMP
        set -l v2_completions (complete --do-complete='demotool ')
        echo 'v2='\$v2_completions
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"v1=demotool v1-only"* ]]
    [[ "$output" == *"v2=demotool v2-only"* ]]
    [[ "$output" != *"v2=demotool v1-only"* ]]
}
