function __mcomp_gen_native --description 'strategy: run a fish-completion generator and cache its output'
    set -l cmd $argv[1]
    set -l cache $argv[2]
    set -l gen $argv[3..-1]
    test -z "$gen"; and return 1

    # Pre-validate: the generator's first token must be a runnable command.
    # Without this, fish's error handler prints a backtrace to the user's
    # terminal at every tab-complete, bypassing `2>/dev/null` on `eval`.
    set -l head (string split ' ' -- $gen)[1]
    if not command -q -- $head
        return 1
    end

    set -l tmp $cache.tmp.$fish_pid
    if not eval $gen >$tmp 2>/dev/null
        rm -f $tmp
        return 1
    end

    # Reject empty or broken generator output. Some tools ship busted
    # completion generators (e.g. urfave/cli leaking template tokens like
    # `%!(string=X)` into fish function names); caching those would spam
    # every shell startup forever.
    #
    # `fish -n` only lexes; it passes garbage like `function __%!_(X)foo`
    # because `(X)` looks lexically like a command substitution. We need a
    # real parse pass, which `fish -c 'source ...'` gives us in a subshell
    # (any side-effects stay contained).
    if test ! -s $tmp; or not env MCOMP_VALIDATE_QUIET=1 fish -c "source $tmp" 2>/dev/null
        rm -f $tmp
        return 1
    end

    mv $tmp $cache
end
