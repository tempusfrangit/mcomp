function __mcomp_load --description 'lazy-load completions for a registered command; re-source when the active version changes'
    set -l cmd $argv[1]

    # Short-circuit when invoked reentrantly by a generator-validation
    # subshell. Many Cobra-generated completion scripts call
    # `complete --do-complete "<cmd> "` at source time, which autoloads our
    # stub, which would otherwise kick off a fresh generate+validate cycle
    # cross-process. That recursion has no in-process memo to guard it.
    test -n "$MCOMP_VALIDATE_QUIET"; and return 0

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
        complete --erase -c $cmd 2>/dev/null

        # Set the memo BEFORE sourcing. Some generated completion scripts
        # reentrantly trigger fish's autoload for this same command (e.g.
        # helm's script does `complete --do-complete "helm "` at source time
        # to flush prior completions). Without a memo entry, the autoload
        # would call __mcomp_load again, erase the specs the outer source is
        # in the middle of registering, and recurse.
        if test -n "$idx"
            set -g __mcomp_loaded_keys[$idx] $key
        else
            set -g -a __mcomp_loaded_cmds $cmd
            set -g -a __mcomp_loaded_keys $key
        end

        source $cache 2>/dev/null
    end
    return 0
end
