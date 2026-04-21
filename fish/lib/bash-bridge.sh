#!/usr/bin/env bash
# fish-mcomp bash completion bridge.
#
# Sub-commands:
#   list-commands <script>               emit commands the script registers completions for
#   query <cmd> <script> <commandline>   emit one completion per line
#
# Hand-rolled. No bass. Supports `complete -F` (function-based) and `complete -C` (external command).
set -u

action=${1:-}
shift || true

_source_bash_completion_libs() {
    for f in \
        /etc/bash_completion \
        /usr/share/bash-completion/bash_completion \
        /opt/homebrew/etc/profile.d/bash_completion.sh \
        /opt/homebrew/share/bash-completion/bash_completion \
        /usr/local/etc/profile.d/bash_completion.sh
    do
        # shellcheck source=/dev/null
        [ -r "$f" ] && { source "$f" 2>/dev/null || true; return; }
    done
}

case "$action" in
    list-commands)
        script=$1
        before=$(complete -p 2>/dev/null || true)
        _source_bash_completion_libs
        # shellcheck disable=SC1090
        source "$script" >/dev/null 2>&1 || true
        after=$(complete -p 2>/dev/null || true)
        # new rows only; strip to the last token, which bash always prints last.
        diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") \
            | awk '/^> complete/ {print $NF}' \
            | sort -u
        ;;
    query)
        cmd=$1
        script=$2
        line=${3-}

        _source_bash_completion_libs
        # shellcheck disable=SC1090
        source "$script" >/dev/null 2>&1 || true

        # Tokenize commandline the way bash itself would at exec time, honoring
        # quotes and backslashes. `eval` on a user-authored commandline is the
        # same pattern bash-completion uses internally (the input is the user's
        # own shell buffer, not untrusted data). If the line has unbalanced
        # quotes mid-edit, fall back to naive whitespace split so at least the
        # common case keeps working.
        if ! eval "COMP_WORDS=( $line )" 2>/dev/null; then
            # shellcheck disable=SC2206
            COMP_WORDS=( $line )
        fi
        if [ -z "$line" ] || [[ "$line" =~ [[:space:]]$ ]]; then
            COMP_WORDS+=("")
        fi
        COMP_CWORD=$(( ${#COMP_WORDS[@]} - 1 ))
        COMP_LINE="$line"
        COMP_POINT=${#COMP_LINE}
        COMP_TYPE=9
        export COMP_LINE COMP_POINT COMP_TYPE

        spec=$(complete -p "$cmd" 2>/dev/null || true)
        [ -z "$spec" ] && exit 0

        func=""
        extcmd=""
        # Walk tokens in spec: complete [opts] cmd
        # -F <func>, -C <cmd>
        # shellcheck disable=SC2206
        toks=( $spec )
        i=0
        while [ $i -lt ${#toks[@]} ]; do
            case "${toks[$i]}" in
                -F) func="${toks[$((i+1))]:-}"; i=$((i+2)) ;;
                -C) extcmd="${toks[$((i+1))]:-}"; extcmd="${extcmd%\'}"; extcmd="${extcmd#\'}"; i=$((i+2)) ;;
                *)  i=$((i+1)) ;;
            esac
        done

        COMPREPLY=()
        cur="${COMP_WORDS[$COMP_CWORD]}"
        prev=""
        [ "$COMP_CWORD" -gt 0 ] && prev="${COMP_WORDS[$((COMP_CWORD-1))]}"

        if [ -n "$func" ]; then
            "$func" "$cmd" "$cur" "$prev" 2>/dev/null || true
            if (( ${#COMPREPLY[@]} > 0 )); then
                printf '%s\n' "${COMPREPLY[@]}"
            fi
        elif [ -n "$extcmd" ]; then
            # External completion command: bash sets COMP_LINE/COMP_POINT and runs it.
            "$extcmd" 2>/dev/null || true
        fi
        exit 0
        ;;
    *)
        echo "unknown action: $action" >&2
        exit 2
        ;;
esac
