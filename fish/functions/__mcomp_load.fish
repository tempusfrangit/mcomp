function __mcomp_load --description 'lazy-load completions for a registered command; re-source when the active version changes'
    set -l cmd $argv[1]
    command -v -- $cmd >/dev/null 2>&1; or return 0

    set -l key (__mcomp_cache_key $cmd); or return 0

    # Session memo. Fish only autoloads the stub file ONCE per session, so the
    # version check lives in this function and is re-entered from the PWD
    # event handler (see conf.d/mcomp.fish) whenever cwd changes.
    set -l idx (contains -i -- $cmd $__mcomp_loaded_cmds 2>/dev/null)
    if test -n "$idx"; and test "$__mcomp_loaded_keys[$idx]" = "$key"
        return 0
    end

    set -l cache (__mcomp_cache_path $cmd $key)

    if not test -f $cache
        set -l row (__mcomp_py reg-get $cmd 2>/dev/null); or return 0
        set -l fields (string split \t -- $row)
        test (count $fields) -ge 1; or return 0
        set -l strategy $fields[1]
        set -l strategy_args
        test (count $fields) -ge 2; and test -n "$fields[2]"; and set strategy_args $fields[2]

        set strategy_args (string replace -a '{shell}' fish -- $strategy_args)
        mkdir -p (dirname $cache)

        switch $strategy
            case native
                __mcomp_gen_native $cmd $cache $strategy_args
            case bash-bridge
                __mcomp_gen_bash $cmd $cache $strategy_args
            case static
                :
            case '*'
                return 0
        end
    end

    if test -f $cache
        # Wipe in-memory completions from the previous version (if any) and
        # re-source. Harmless on first load (there's nothing to erase).
        complete --erase -c $cmd 2>/dev/null
        source $cache 2>/dev/null

        if test -n "$idx"
            set -g __mcomp_loaded_keys[$idx] $key
        else
            set -g -a __mcomp_loaded_cmds $cmd
            set -g -a __mcomp_loaded_keys $key
        end
    end
    return 0
end
